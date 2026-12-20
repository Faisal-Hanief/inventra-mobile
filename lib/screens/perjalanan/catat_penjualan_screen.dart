import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../scan/scan_dokumen.dart';

/// Catat penjualan satu nota (khusus pemilik) dari barang yang ada di mobil.
/// Stok gudang tidak berubah di sini; yang dicek adalah sisa muatan di mobil.
class CatatPenjualanScreen extends StatefulWidget {
  const CatatPenjualanScreen({super.key, required this.id, this.tokoId, this.autoScan = false});
  final int id;
  final int? tokoId;
  final bool autoScan;

  @override
  State<CatatPenjualanScreen> createState() => _CatatPenjualanScreenState();
}

class _Item {
  _Item(this.m, double harga)
      : jumlah = TextEditingController(),
        harga = TextEditingController(text: harga > 0 ? angkaIsian(harga) : ''),
        beratBaru = TextEditingController();
  final Map<String, dynamic> m;
  final TextEditingController jumlah;
  final TextEditingController harga;
  final TextEditingController beratBaru; // isian berat satu bal (barang per kg)
  final List<double> berat = []; // berat tiap bal, mis. [20.1, 20.5, 21.2]
  bool dicek = false;

  int get barangId => m['barang_id'] as int;
  double get diMobil => toDouble(m['di_mobil']);

  /// true: dijual per bal, harga per kg (PE, tambang 3-8 mm, polibag)
  bool get perKg => m['harga_per_kg'] == true;
  double get totalBerat => berat.fold(0, (t, b) => t + b);
  double get banyak => perKg ? berat.length.toDouble() : bacaAngka(jumlah.text);
  double get subtotal => (perKg ? totalBerat : bacaAngka(jumlah.text)) * bacaAngka(harga.text);

  void dispose() {
    jumlah.dispose();
    harga.dispose();
    beratBaru.dispose();
  }
}

class _CatatPenjualanScreenState extends State<CatatPenjualanScreen> {
  Map<String, dynamic>? _p;
  String? _error;
  int? _tokoId;
  String _bayar = 'cash';
  final List<_Item> _item = [];
  final _catatan = TextEditingController();
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    _tokoId = widget.tokoId;
    _muat().then((_) {
      if (widget.autoScan && mounted) _scan();
    });
  }

  @override
  void dispose() {
    for (final i in _item) {
      i.dispose();
    }
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      final data = await Api.instance.get('/perjalanan/${widget.id}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _p = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<Map<String, dynamic>> get _toko => ((_p?['toko'] as List?) ?? []).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _diMobil => ((_p?['muatan'] as List?) ?? [])
      .cast<Map<String, dynamic>>()
      .where((m) => toDouble(m['di_mobil']) > 0 && !_item.any((i) => i.barangId == m['barang_id']))
      .toList();

  double get _total => _item.fold(0, (t, i) => t + i.subtotal);

  Future<void> _tambah() async {
    final m = await _pilihMuatan();
    if (m == null) return;
    setState(() => _item.add(_Item(m, toDouble(m['harga_jual']))));
  }

  Future<Map<String, dynamic>?> _pilihMuatan() async {
    final pilihan = _diMobil;
    if (pilihan.isEmpty) {
      tampilPesan(context, 'Semua barang di mobil sudah ada di nota ini.');
      return null;
    }
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .75),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 22, 24, 8),
            child: Text('Barang di mobil', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final m in pilihan)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(m['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${m['kode_barang']} · di mobil ${angka(toDouble(m['di_mobil']))} ${m['satuan'] ?? ''}'),
                  onTap: () => Navigator.pop(ctx, m),
                ),
            ]),
          ),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  // ---------- Scan AI ----------
  int? _aiScanId;
  final List<Map<String, dynamic>> _belumDikenali = [];
  bool _panelAI = false;
  List<String> _diisiAI = [];
  List<String> _peringatanAI = [];

  Future<void> _scan() async {
    final h = await scanDokumen(context, jenis: 'nota_penjualan', perjalananId: widget.id);
    if (h == null || !mounted) return;
    final hasil = h['hasil'] as Map<String, dynamic>;
    final saran = h['saran'] as Map<String, dynamic>;
    final muatan = ((_p?['muatan'] as List?) ?? []).cast<Map<String, dynamic>>();
    var masuk = 0;
    final belum = <Map<String, dynamic>>[];

    setState(() {
      _aiScanId = h['ai_scan_id'] as int;
      final toko = saran['toko'] as Map<String, dynamic>?;
      if (toko != null && _toko.any((t) => t['id'] == toko['id'])) _tokoId = toko['id'] as int;
      if (hasil['metode_bayar'] == 'cash' || hasil['metode_bayar'] == 'tempo') _bayar = hasil['metode_bayar'] as String;

      for (final i in (saran['items'] as List).cast<Map<String, dynamic>>()) {
        final cocok = i['barang'] as Map<String, dynamic>?;
        final m = cocok == null
            ? null
            : muatan.where((x) => x['barang_id'] == cocok['barang_id'] && toDouble(x['di_mobil']) > 0).firstOrNull;
        if (m == null || _item.any((x) => x.barangId == m['barang_id'])) {
          belum.add({...i, if (cocok != null) 'catatan': '${cocok['nama']} tidak ada di muatan mobil'});
          continue;
        }
        final harga = (i['harga_satuan'] as num?)?.toDouble() ?? toDouble(m['harga_jual']);
        final item = _Item(m, harga)
          ..jumlah.text = i['jumlah'] == null ? '' : angkaIsian((i['jumlah'] as num).toDouble())
          ..dicek = i['ada_tanda_x'] == true;
        item.berat.addAll(((i['rincian_berat'] as List?) ?? []).map((b) => (b as num).toDouble()));
        _item.add(item);
        masuk++;
      }
      _belumDikenali
        ..clear()
        ..addAll(belum);
    });

    final namaToko = hasil['nama_pembeli'];
    final toko = saran['toko'] as Map<String, dynamic>?;
    final peringatan = <String>[
      if (toko == null && namaToko != null) 'Toko "$namaToko" tidak dikenali di rute ini. Pilih manual.',
      if (toko != null && (toko['yakin'] as num) < 80) 'Tertulis "$namaToko", disarankan ${toko['nama']}. Pastikan benar.',
      if (hasil['metode_bayar'] == null) 'Cara bayar tidak tertulis. Pilih cash atau tempo.',
      if (masuk == 0 && belum.isEmpty) 'Tidak ada barang yang terbaca. Tambahkan manual.',
      if ((hasil['catatan_pembacaan'] as String?)?.trim().isNotEmpty == true) 'Catatan AI: ${hasil['catatan_pembacaan']}',
    ];
    setState(() {
      _panelAI = true;
      _diisiAI = [
        if (toko != null) 'toko',
        if (hasil['metode_bayar'] != null) 'cara bayar',
        if (masuk > 0) '$masuk barang (jumlah, harga, berat)',
      ];
      _peringatanAI = peringatan;
    });
  }

  Future<void> _pilihUntuk(Map<String, dynamic> i) async {
    final m = await _pilihMuatan();
    if (m == null || !mounted) return;
    final harga = (i['harga_satuan'] as num?)?.toDouble() ?? toDouble(m['harga_jual']);
    setState(() {
      _item.add(_Item(m, harga)
        ..jumlah.text = i['jumlah'] == null ? '' : angkaIsian((i['jumlah'] as num).toDouble())
        ..dicek = i['ada_tanda_x'] == true
        ..berat.addAll(((i['rincian_berat'] as List?) ?? []).map((b) => (b as num).toDouble())));
      _belumDikenali.remove(i);
    });
    ingatNamaBarang(i['nama_dokumen'] as String, m['barang_id'] as int);
  }

  String? _cek() {
    if (_item.isEmpty) return 'Tambahkan minimal satu barang.';
    for (final i in _item) {
      final j = i.banyak;
      if (j <= 0) return i.perKg ? 'Isi berat tiap bal ${i.m['nama']}.' : 'Isi jumlah ${i.m['nama']}.';
      if (j > i.diMobil + 0.001) return '${i.m['nama']} melebihi barang di mobil (${angka(i.diMobil)}).';
      if (i.harga.text.trim().isEmpty) return 'Isi harga ${i.m['nama']}.';
    }
    return null;
  }

  Future<void> _simpan() async {
    final salah = _cek();
    if (salah != null) {
      tampilPesan(context, salah, error: true);
      return;
    }
    setState(() => _menyimpan = true);
    try {
      final hasil = await Api.instance.post('/perjalanan/${widget.id}/penjualan', data: {
        'customer_id': ?_tokoId,
        'tanggal': DateTime.now().toIso8601String().substring(0, 10),
        'metode_bayar': _bayar,
        if (_catatan.text.trim().isNotEmpty) 'catatan': _catatan.text.trim(),
        'ai_scan_id': ?_aiScanId,
        'items': [
          for (final i in _item)
            {
              'barang_id': i.barangId,
              'jumlah': i.banyak,
              'harga_satuan': bacaAngka(i.harga.text),
              'sudah_dicek': i.dicek,
              if (i.perKg) 'rincian_berat': i.berat,
            },
        ],
      }) as Map<String, dynamic>;
      if (!mounted) return;
      tampilPesan(context, 'Nota ${hasil['no_penjualan']} tersimpan · ${rupiah(toDouble(hasil['total']))}');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      final rinci = e.errors?.values.expand((v) => v is List ? v : [v]).join('\n');
      if (mounted) tampilPesan(context, rinci?.isNotEmpty == true ? rinci! : e.message, error: true);
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rute = _p?['rute'] as Map<String, dynamic>?;
    return Scaffold(
      appBar: AppBar(title: Text(rute == null ? 'Catat penjualan' : 'Penjualan · ${namaRute(rute)}')),
      body: _p == null
          ? Center(child: _error != null ? PesanGagal(pesan: _error!, onUlang: _muat) : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 140), children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _scan,
                icon: const Icon(Icons.document_scanner_outlined),
                label: const Text('Scan nota penjualan (isi otomatis)'),
              ),
              if (_panelAI)
                KartuHasilAI(
                  judul: 'Terbaca: nota penjualan',
                  diisi: _diisiAI,
                  peringatan: _peringatanAI,
                  onTutup: () => setState(() => _panelAI = false),
                ),
              const JudulBagian('Toko'),
              DropdownButtonFormField<int?>(
                initialValue: _tokoId,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.storefront_outlined)),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Tanpa toko / pembeli umum')),
                  for (final t in _toko)
                    DropdownMenuItem<int?>(
                      value: t['id'] as int,
                      child: Text(
                        '${t['nama_toko']}${t['daerah'] != null ? ' · ${t['daerah']}' : ''}'
                        '${t['sudah_dicatat'] == true ? '  ✓' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _tokoId = v),
              ),
              const JudulBagian('Pembayaran'),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'cash', label: Text('Cash · nota putih')),
                  ButtonSegment(value: 'tempo', label: Text('Tempo · nota merah')),
                ],
                selected: {_bayar},
                onSelectionChanged: (s) => setState(() => _bayar = s.first),
              ),
              JudulBagian(
                'Barang',
                aksi: TextButton.icon(onPressed: _tambah, icon: const Icon(Icons.add_rounded), label: const Text('Tambah')),
              ),
              if (_belumDikenali.isNotEmpty)
                KartuBelumDikenali(
                  items: _belumDikenali,
                  onPilih: _pilihUntuk,
                  onHapus: (i) => setState(() => _belumDikenali.remove(i)),
                ),
              if (_item.isEmpty && _belumDikenali.isEmpty)
                const KartuPutih(
                  child: Text('Belum ada barang. Tekan "Tambah" lalu pilih dari muatan mobil.',
                      style: TextStyle(color: AppColors.muted)),
                ),
              for (final i in _item)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: KartuPutih(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(i.m['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('Di mobil ${angka(i.diMobil)} ${i.m['satuan'] ?? ''}',
                                style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                          ]),
                        ),
                        IconButton(
                          onPressed: () => setState(() {
                            _item.remove(i);
                            i.dispose();
                          }),
                          icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      if (i.perKg) _IsianBerat(item: i, onUbah: () => setState(() {})),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Row(children: [
                          if (!i.perKg) Expanded(
                            flex: 2,
                            child: TextField(
                              controller: i.jumlah,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(labelText: 'Jumlah', suffixText: i.m['satuan'] as String?, isDense: true),
                            ),
                          ),
                          if (!i.perKg) const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: i.harga,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: i.perKg ? 'Harga per kg' : 'Harga satuan',
                                prefixText: 'Rp ',
                                isDense: true,
                              ),
                            ),
                          ),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 12, 8, 0),
                        child: Row(children: [
                          Expanded(
                            child: Text(
                              i.perKg ? '${i.berat.length} bal · ${angka(i.totalBerat)} kg' : '',
                              style: const TextStyle(fontSize: 13, color: AppColors.muted),
                            ),
                          ),
                          Text(rupiah(i.subtotal), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              const JudulBagian('Catatan'),
              TextField(controller: _catatan, maxLines: 2, decoration: const InputDecoration(hintText: 'Opsional')),
            ]),
      bottomNavigationBar: _p == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 20, offset: Offset(0, -6))],
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Total nota', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                      Text(rupiah(_total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
                    ]),
                  ),
                  SizedBox(
                    width: 170,
                    child: TombolGradient(label: 'Simpan nota', memuat: _menyimpan, onPressed: _simpan),
                  ),
                ]),
              ),
            ),
    );
  }
}

/// Isian berat per bal: ketik berat satu bal, tekan +, ulangi. Tiap berat jadi chip yang bisa dihapus.
class _IsianBerat extends StatelessWidget {
  const _IsianBerat({required this.item, required this.onUbah});
  final _Item item;
  final VoidCallback onUbah;

  void _tambah(BuildContext context) {
    final b = bacaAngka(item.beratBaru.text);
    if (b <= 0) return;
    if (item.berat.length + 1 > item.diMobil + 0.001) {
      tampilPesan(context, 'Bal di mobil hanya ${angka(item.diMobil)}.', error: true);
      return;
    }
    item.berat.add(b);
    item.beratBaru.clear();
    onUbah();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Berat tiap bal (kg)', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 6),
          if (item.berat.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var n = 0; n < item.berat.length; n++)
                InputChip(
                  label: Text(angka(item.berat[n])),
                  visualDensity: VisualDensity.compact,
                  onDeleted: () {
                    item.berat.removeAt(n);
                    onUbah();
                  },
                ),
            ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: item.beratBaru,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _tambah(context),
                decoration: const InputDecoration(hintText: 'mis. 20,1', suffixText: 'kg', isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(onPressed: () => _tambah(context), icon: const Icon(Icons.add_rounded)),
          ]),
        ]),
      );
}
