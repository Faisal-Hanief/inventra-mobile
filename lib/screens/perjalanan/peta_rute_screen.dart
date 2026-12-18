import 'package:dio/dio.dart' show Dio, BaseOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../state/auth_provider.dart';
import '../../widgets/common.dart';

/// Peta toko dalam satu rute: titik bernomor sesuai urutan kunjungan dan garis antar titik.
/// Bukan pelacakan GPS. Pemilik menandai lokasi toko dengan menggeser peta ke bawah pin tengah,
/// atau lewat jalan pintas: cari daerah, lokasi HP saat ini, atau tempel koordinat Google Maps.
class PetaRuteScreen extends StatefulWidget {
  const PetaRuteScreen({super.key, required this.perjalananId});
  final int perjalananId;

  @override
  State<PetaRuteScreen> createState() => _PetaRuteScreenState();
}

class _PetaRuteScreenState extends State<PetaRuteScreen> {
  static const _bandarLampung = LatLng(-5.4292, 105.2610);
  final _peta = MapController();

  Map<String, dynamic>? _rute;
  List<Map<String, dynamic>> _toko = [];
  Set<int> _sudahDicatat = {};
  String? _error;

  int? _memilihId; // toko yang sedang ditandai lokasinya
  bool _menyimpan = false;
  bool _mencariGps = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final p = await Api.instance.get('/perjalanan/${widget.perjalananId}') as Map<String, dynamic>;
      final rute = p['rute'] as Map<String, dynamic>;
      final toko = await Api.instance.get('/rute/${rute['id']}/customer') as List;
      if (!mounted) return;
      setState(() {
        _rute = rute;
        _toko = toko.cast<Map<String, dynamic>>();
        _sudahDicatat = {
          for (final t in (p['toko'] as List).cast<Map<String, dynamic>>())
            if (t['sudah_dicatat'] == true) t['id'] as int,
        };
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  LatLng? _lokasi(Map<String, dynamic> t) {
    final lat = (t['latitude'] as num?)?.toDouble();
    final lng = (t['longitude'] as num?)?.toDouble();
    return lat == null || lng == null ? null : LatLng(lat, lng);
  }

  List<LatLng> get _titik => [for (final t in _toko) ?_lokasi(t)];

  void _mulaiTandai(Map<String, dynamic> t) {
    setState(() => _memilihId = t['id'] as int);
    final ada = _lokasi(t);
    if (ada != null) _peta.move(ada, 17);
  }

  void _batal() => setState(() => _memilihId = null);

  /// Cari nama daerah / jalan lewat OpenStreetMap (Nominatim), lalu geser peta ke sana.
  Future<void> _cariDaerah(String awal) async {
    final q = TextEditingController(text: awal);
    final hasil = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _CariDaerah(controller: q),
    );
    if (hasil != null) _peta.move(hasil, 17);
  }

  Future<void> _lokasiSaya() async {
    setState(() => _mencariGps = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw 'GPS di HP sedang mati. Nyalakan lokasi dulu.';
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
      if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) {
        throw 'Izin lokasi ditolak.';
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      _peta.move(LatLng(pos.latitude, pos.longitude), 18);
      if (mounted) tampilPesan(context, 'Peta dipindah ke lokasi HP. Geser sedikit jika perlu.');
    } catch (e) {
      if (mounted) tampilPesan(context, e is String ? e : 'Lokasi HP tidak didapat. Coba lagi di luar ruangan.', error: true);
    } finally {
      if (mounted) setState(() => _mencariGps = false);
    }
  }

  /// Terima teks "-5.39, 105.26" atau link Google Maps yang berisi koordinat.
  Future<void> _tempelKoordinat() async {
    final clip = (await Clipboard.getData('text/plain'))?.text ?? '';
    if (!mounted) return;
    final c = TextEditingController(text: _bacaKoordinat(clip) == null ? '' : clip.trim());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tempel koordinat'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Di Google Maps: tekan lama lokasi toko, lalu salin angka koordinat yang muncul (mis. -5.3971, 105.2668).',
              style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 12),
          TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: '-5.3971, 105.2668')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Pakai')),
        ],
      ),
    );
    if (ok != true) return;
    final ll = _bacaKoordinat(c.text);
    if (ll == null) {
      if (mounted) tampilPesan(context, 'Koordinat tidak terbaca. Contoh: -5.3971, 105.2668', error: true);
      return;
    }
    _peta.move(ll, 18);
  }

  static LatLng? _bacaKoordinat(String teks) {
    final m = RegExp(r'(-?\d{1,2}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)').firstMatch(teks);
    if (m == null) return null;
    final lat = double.parse(m.group(1)!);
    final lng = double.parse(m.group(2)!);
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    return LatLng(lat, lng);
  }

  Future<void> _simpanLokasi() async {
    final id = _memilihId;
    if (id == null) return;
    final titik = _peta.camera.center;
    setState(() => _menyimpan = true);
    try {
      await Api.instance.patch('/customer/$id/lokasi', data: {'latitude': titik.latitude, 'longitude': titik.longitude});
      if (!mounted) return;
      tampilPesan(context, 'Lokasi toko disimpan');
      setState(() => _memilihId = null);
      await _muat();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_rute == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Peta rute')),
        body: Center(child: _error != null ? PesanGagal(pesan: _error!, onUlang: _muat) : const CircularProgressIndicator()),
      );
    }
    final pemilik = context.watch<AuthProvider>().user!.isPemilik;
    final titik = _titik;
    final memilih = _memilihId == null ? null : _toko.firstWhere((t) => t['id'] == _memilihId);

    return Scaffold(
      appBar: AppBar(title: Text('Peta · ${namaRute(_rute!)}')),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            FlutterMap(
              mapController: _peta,
              options: MapOptions(
                initialCenter: titik.isEmpty ? _bandarLampung : titik.first,
                initialZoom: titik.isEmpty ? 12 : 15,
                initialCameraFit: titik.length >= 2
                    ? CameraFit.coordinates(coordinates: titik, padding: const EdgeInsets.all(60), maxZoom: 16)
                    : null,
                onTap: (_, ll) {
                  if (_memilihId != null) _peta.move(ll, _peta.camera.zoom);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.megabuwana.inventra_mobile',
                ),
                if (titik.length >= 2)
                  PolylineLayer(polylines: [
                    Polyline(points: titik, strokeWidth: 4, color: AppColors.blue.withValues(alpha: .7)),
                  ]),
                MarkerLayer(markers: [
                  for (final t in _toko)
                    if (_lokasi(t) != null && t['id'] != _memilihId)
                      Marker(
                        point: _lokasi(t)!,
                        width: 44,
                        height: 44,
                        child: _Pin(
                          label: '${t['urutan'] ?? '•'}',
                          warna: _sudahDicatat.contains(t['id']) ? AppColors.aman : AppColors.navy,
                        ),
                      ),
                ]),
                SafeArea(
                  child: ExpandableAttributionLayer(
                    expandedBuilder: (_) => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ),
              ],
            ),
            if (memilih != null)
              const IgnorePointer(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 48), // ujung pin tepat di tengah peta
                    child: Icon(Icons.location_on, size: 52, color: Color(0xFFF43F5E),
                        shadows: [Shadow(color: Color(0x660F172A), blurRadius: 8)]),
                  ),
                ),
              ),
            if (memilih != null)
              Positioned(
                left: 12,
                right: 12,
                top: 12,
                child: Material(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(children: [
                      const Icon(Icons.touch_app_rounded, color: Colors.white),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Geser peta sampai pin merah tepat di ${memilih['nama_toko']}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      ),
                      TextButton(
                        onPressed: _batal,
                        child: const Text('Batal', style: TextStyle(color: Colors.white)),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .38),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 20, offset: Offset(0, -6))],
          ),
          child: SafeArea(
            top: false,
            child: memilih != null
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        _Alat(ikon: Icons.search_rounded, label: 'Cari daerah', onTap: () => _cariDaerah((memilih['daerah'] as String?) ?? '')),
                        _Alat(
                          ikon: Icons.my_location_rounded,
                          label: _mencariGps ? 'Mencari…' : 'Lokasi HP',
                          onTap: _mencariGps ? null : _lokasiSaya,
                        ),
                        _Alat(ikon: Icons.content_paste_rounded, label: 'Tempel koordinat', onTap: _tempelKoordinat),
                      ]),
                      const SizedBox(height: 12),
                      TombolGradient(
                        label: 'Simpan lokasi ${memilih['nama_toko']}',
                        icon: Icons.check_rounded,
                        memuat: _menyimpan,
                        onPressed: _simpanLokasi,
                      ),
                    ]),
                  )
                : ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 8), children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Text('${_toko.length} toko · ${titik.length} sudah punya lokasi',
                          style: const TextStyle(color: AppColors.muted)),
                    ),
                    for (final t in _toko)
                      ListTile(
                        onTap: _lokasi(t) == null ? null : () => _peta.move(_lokasi(t)!, 16),
                        leading: _Pin(
                          label: '${t['urutan'] ?? '•'}',
                          warna: _sudahDicatat.contains(t['id']) ? AppColors.aman : AppColors.navy,
                          kecil: true,
                        ),
                        title: Text(t['nama_toko'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          _lokasi(t) == null ? '${t['daerah'] ?? '-'} · belum ada lokasi' : (t['daerah'] as String?) ?? '-',
                          style: TextStyle(color: _lokasi(t) == null ? AppColors.menipis : AppColors.muted),
                        ),
                        trailing: pemilik
                            ? TextButton.icon(
                                onPressed: () => _mulaiTandai(t),
                                icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                                label: Text(_lokasi(t) == null ? 'Tandai' : 'Ubah'),
                              )
                            : null,
                      ),
                  ]),
          ),
        ),
      ]),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.label, required this.warna, this.kecil = false});
  final String label;
  final Color warna;
  final bool kecil;

  @override
  Widget build(BuildContext context) => Container(
        width: kecil ? 36 : 44,
        height: kecil ? 36 : 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: warna,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      );
}

class _Alat extends StatelessWidget {
  const _Alat({required this.ikon, required this.label, required this.onTap});
  final IconData ikon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(14)),
                child: Icon(ikon, color: AppColors.blue),
              ),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

/// Pencarian nama daerah/jalan memakai Nominatim (OpenStreetMap), dibatasi ke Indonesia.
class _CariDaerah extends StatefulWidget {
  const _CariDaerah({required this.controller});
  final TextEditingController controller;

  @override
  State<_CariDaerah> createState() => _CariDaerahState();
}

class _CariDaerahState extends State<_CariDaerah> {
  static final _dio = Dio(BaseOptions(
    baseUrl: 'https://nominatim.openstreetmap.org',
    headers: {'User-Agent': 'INVENTRA/1.0 (com.megabuwana.inventra_mobile)'},
    connectTimeout: const Duration(seconds: 10),
  ));
  List<Map<String, dynamic>> _hasil = [];
  bool _memuat = false;
  String? _pesan;

  Future<void> _cari() async {
    final q = widget.controller.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _memuat = true;
      _pesan = null;
    });
    try {
      final res = await _dio.get('/search', queryParameters: {
        'q': q.toLowerCase().contains('lampung') ? q : '$q, Bandar Lampung',
        'format': 'json',
        'limit': 8,
        'countrycodes': 'id',
      });
      final data = (res.data as List).cast<Map<String, dynamic>>();
      setState(() {
        _hasil = data;
        _pesan = data.isEmpty ? 'Tidak ditemukan. Coba nama jalan atau kelurahan terdekat.' : null;
      });
    } catch (_) {
      setState(() => _pesan = 'Pencarian gagal. Periksa koneksi internet.');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: TextField(
                controller: widget.controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _cari(),
                decoration: InputDecoration(
                  hintText: 'Nama jalan, kelurahan, atau tempat',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(onPressed: _cari, icon: const Icon(Icons.arrow_forward_rounded)),
                ),
              ),
            ),
            if (_memuat) const LinearProgressIndicator(),
            if (_pesan != null)
              Padding(padding: const EdgeInsets.all(20), child: Text(_pesan!, style: const TextStyle(color: AppColors.muted))),
            Expanded(
              child: ListView(children: [
                for (final h in _hasil)
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(h['display_name'] as String, maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.pop(
                      context,
                      LatLng(double.parse(h['lat'] as String), double.parse(h['lon'] as String)),
                    ),
                  ),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Data pencarian © OpenStreetMap contributors', style: TextStyle(fontSize: 11, color: AppColors.muted)),
            ),
          ]),
        ),
      );
}
