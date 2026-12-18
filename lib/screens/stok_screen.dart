import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/nav_shell.dart';
import 'scan_qr_screen.dart';

/// Daftar stok dengan pencarian dan filter status.
/// [awalFilter] dipakai saat dibuka dari notifikasi (filter "perlu").
class StokScreen extends StatefulWidget {
  const StokScreen({super.key, this.awalFilter = 'semua', this.denganKembali = false});
  final String awalFilter;
  final bool denganKembali;

  @override
  State<StokScreen> createState() => _StokScreenState();
}

class _StokScreenState extends State<StokScreen> {
  static const _filter = {'semua': 'Semua', 'perlu': 'Perlu diisi', 'habis': 'Habis', 'aman': 'Aman'};

  late String _status = widget.awalFilter;
  final _cari = TextEditingController();
  Timer? _jeda;
  List<Map<String, dynamic>> _barang = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    sinyalTab.addListener(_tabDibuka);
    _muat();
  }

  @override
  void dispose() {
    sinyalTab.removeListener(_tabDibuka);
    _jeda?.cancel();
    _cari.dispose();
    super.dispose();
  }

  Future<void> _buka(int id) async {
    await context.push('/barang/$id');
    _muat(); // stok bisa berubah setelah penyesuaian
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final data = await Api.instance.get('/barang', query: {
        if (_cari.text.trim().isNotEmpty) 'search': _cari.text.trim(),
        if (_status != 'semua') 'status': _status,
      }) as List;
      if (!mounted) return;
      setState(() {
        _barang = data.cast<Map<String, dynamic>>();
        _error = null;
        _memuat = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _memuat = false;
      });
    }
  }

  void _ketik(String _) {
    _jeda?.cancel();
    _jeda = Timer(const Duration(milliseconds: 400), _muat);
  }

  void _tabDibuka() {
    if (sinyalTab.index == 1 && mounted) _muat();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _muat,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: GradientHeader(
              paddingBawah: 20,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (widget.denganKembali)
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    ),
                  const Text('Stok barang', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 4),
                Text('${_barang.length} barang ditampilkan', style: const TextStyle(color: Color(0xFFDBEAFE))),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _cari,
                      onChanged: _ketik,
                      decoration: InputDecoration(
                        hintText: 'Cari nama atau kode',
                        prefixIcon: const Icon(Icons.search),
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filledTonal(
                    tooltip: 'Scan QR barang',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: .18),
                      fixedSize: const Size(52, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () async {
                      final kode = await Navigator.of(context)
                          .push<String>(MaterialPageRoute(builder: (_) => const ScanQrScreen()));
                      if (kode == null) return;
                      try {
                        final b = await Api.instance.get('/barang/kode/${Uri.encodeComponent(kode)}') as Map<String, dynamic>;
                        await _buka(b['id'] as int);
                      } on ApiException catch (e) {
                        if (context.mounted) tampilPesan(context, e.message, error: true);
                      }
                    },
                    icon: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white),
                  ),
                ]),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final e in _filter.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChipFilter(
                          label: e.value,
                          aktif: _status == e.key,
                          onTap: () {
                            setState(() => _status = e.key);
                            _muat();
                          },
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
          if (_memuat && _barang.isEmpty)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            SliverFillRemaining(child: Center(child: PesanGagal(pesan: _error!, onUlang: _muat)))
          else if (_barang.isEmpty)
            const SliverFillRemaining(
              child: Center(child: Text('Tidak ada barang yang cocok.', style: TextStyle(color: AppColors.muted))),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              sliver: SliverList.separated(
                itemCount: _barang.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _KartuBarang(_barang[i], onTap: () => _buka(_barang[i]['id'] as int)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _KartuBarang extends StatelessWidget {
  const _KartuBarang(this.b, {required this.onTap});
  final Map<String, dynamic> b;
  final VoidCallback onTap;

  static const _warnaJenis = [
    (Color(0xFFDBEAFE), Color(0xFF1E40AF)),
    (Color(0xFFEDE9FE), Color(0xFF6D28D9)),
    (Color(0xFFCCFBF1), Color(0xFF0F766E)),
    (Color(0xFFFEF3C7), Color(0xFFB45309)),
    (Color(0xFFDCFCE7), Color(0xFF15803D)),
    (Color(0xFFFCE7F3), Color(0xFFBE185D)),
  ];

  @override
  Widget build(BuildContext context) {
    final stok = toDouble(b['stok']);
    final minimum = toDouble(b['stok_minimum']);
    final status = b['status_stok'] as String;
    final (bg, fg) = _warnaJenis[(b['jenis_barang_id'] as int) % _warnaJenis.length];
    final warnaBar = switch (status) {
      'habis' => const Color(0xFFEF4444),
      'menipis' => const Color(0xFFF59E0B),
      _ => const Color(0xFF22C55E),
    };
    final kode = (b['kode_barang'] ?? '') as String;
    final inisial = kode.length >= 2 ? kode.substring(0, 2) : '?';

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: KartuPutih(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
          child: Text(inisial, style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${b['nama']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              Text('${angka(stok)} ${b['satuan'] ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: minimum <= 0 ? 1 : (stok / (minimum * 4)).clamp(0.03, 1.0),
                minHeight: 6,
                backgroundColor: const Color(0xFFF1F5F9),
                color: warnaBar,
              ),
            ),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Text('${b['kode_barang']} · min ${angka(minimum)} ${b['satuan'] ?? ''}',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ),
              StatusPill(status),
            ]),
          ]),
        ),
      ]),
      ),
    );
  }
}
