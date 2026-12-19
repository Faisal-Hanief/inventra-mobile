import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/auth_provider.dart';
import '../widgets/common.dart';

/// Detail satu barang + riwayat mutasi stok. Pemilik bisa ubah stok minimum dan menyesuaikan stok.
class DetailBarangScreen extends StatefulWidget {
  const DetailBarangScreen({super.key, required this.id});
  final int id;

  @override
  State<DetailBarangScreen> createState() => _DetailBarangScreenState();
}

class _DetailBarangScreenState extends State<DetailBarangScreen> {
  Map<String, dynamic>? _b;
  List<Map<String, dynamic>> _riwayat = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final hasil = await Future.wait([
        Api.instance.get('/barang/${widget.id}'),
        Api.instance.get('/barang/${widget.id}/riwayat', query: {'limit': 50}),
      ]);
      if (!mounted) return;
      setState(() {
        _b = hasil[0] as Map<String, dynamic>;
        _riwayat = (hasil[1] as List).cast<Map<String, dynamic>>();
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _ubahMinimum() async {
    final b = _b!;
    final c = TextEditingController(text: angkaIsian(toDouble(b['stok_minimum'])));
    final ok = await _lembar(
      judul: 'Stok minimum',
      keterangan: 'Notifikasi muncul jika stok sama atau di bawah angka ini.',
      isian: [IsianAngka(controller: c, label: 'Stok minimum', akhiran: b['satuan'] as String?, autofocus: true)],
      tombol: 'Simpan',
    );
    if (ok != true) return;
    try {
      await Api.instance.patch('/barang/${widget.id}/stok-minimum', data: {'stok_minimum': bacaAngka(c.text)});
      if (mounted) tampilPesan(context, 'Stok minimum diperbarui');
      await _muat();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  Future<void> _sesuaikan() async {
    final b = _b!;
    final fisik = TextEditingController(text: angkaIsian(toDouble(b['stok'])));
    final alasan = TextEditingController();
    final ok = await _lembar(
      judul: 'Penyesuaian stok',
      keterangan: 'Isi jumlah hasil hitung fisik di gudang. Stok di sistem: ${angka(toDouble(b['stok']))} ${b['satuan'] ?? ''}.',
      isian: [
        IsianAngka(controller: fisik, label: 'Stok fisik', akhiran: b['satuan'] as String?, autofocus: true),
        const SizedBox(height: 12),
        TextField(
          controller: alasan,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Alasan *', hintText: 'mis. stok opname, barang rusak'),
        ),
      ],
      tombol: 'Sesuaikan stok',
    );
    if (ok != true) return;
    if (alasan.text.trim().length < 5) {
      if (mounted) tampilPesan(context, 'Alasan wajib diisi (minimal 5 huruf).', error: true);
      return;
    }
    try {
      await Api.instance.post('/penyesuaian-stok', data: {
        'barang_id': widget.id,
        'stok_fisik': bacaAngka(fisik.text),
        'alasan': alasan.text.trim(),
      });
      if (mounted) tampilPesan(context, 'Stok disesuaikan');
      await _muat();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  Future<bool?> _lembar({
    required String judul,
    required String keterangan,
    required List<Widget> isian,
    required String tombol,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 22, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(judul, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(keterangan, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 18),
          ...isian,
          const SizedBox(height: 20),
          TombolGradient(label: tombol, onPressed: () => Navigator.pop(ctx, true)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    if (b == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: _error != null ? PesanGagal(pesan: _error!, onUlang: _muat) : const CircularProgressIndicator()),
      );
    }
    final pemilik = context.watch<AuthProvider>().user!.isPemilik;
    final sat = (b['satuan'] as String?) ?? '';

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(padding: EdgeInsets.zero, children: [
          GradientHeader(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconButton(
                  style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .16)),
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
                const Spacer(),
                StatusPill(b['status_stok'] as String? ?? 'aman'),
              ]),
              const SizedBox(height: 14),
              Text(b['nama'] as String, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${b['kode_barang']} · ${b['jenis'] ?? '-'}', style: const TextStyle(color: Color(0xCCFFFFFF))),
              const SizedBox(height: 18),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(angka(toDouble(b['stok'])),
                    style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('$sat di gudang', style: const TextStyle(color: Color(0xCCFFFFFF))),
                ),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              KartuPutih(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  _Baris(
                    'Stok minimum',
                    '${angka(toDouble(b['stok_minimum']))} $sat',
                    aksi: pemilik ? IconButton(onPressed: _ubahMinimum, icon: const Icon(Icons.edit_rounded, size: 20)) : null,
                  ),
                  if (b['ukuran'] != null) _Baris('Ukuran', '${b['ukuran']}'),
                  if (b['merek'] != null) _Baris('Merek', '${b['merek']}'),
                  if (b['harga_jual'] != null)
                    _Baris(
                      b['harga_per_kg'] == true ? 'Harga jual per kg (patokan)' : 'Harga jual (patokan)',
                      rupiah(toDouble(b['harga_jual'])),
                    ),
                  if (b['harga_per_kg'] == true) const _Baris('Cara jual', 'Per bal, ditimbang'),
                ]),
              ),
              if (pemilik) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _sesuaikan,
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Penyesuaian stok (hitung fisik)'),
                ),
              ],
              JudulBagian('Riwayat stok', aksi: Text('${_riwayat.length} terakhir', style: const TextStyle(color: AppColors.muted))),
              if (_riwayat.isEmpty)
                const KartuPutih(child: Text('Belum ada riwayat.', style: TextStyle(color: AppColors.muted)))
              else
                KartuPutih(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    for (var i = 0; i < _riwayat.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 70, endIndent: 16),
                      _BarisMutasi(m: _riwayat[i], satuan: sat),
                    ],
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  const _Baris(this.label, this.nilai, {this.aksi});
  final String label;
  final String nilai;
  final Widget? aksi;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(18, aksi == null ? 12 : 2, aksi == null ? 18 : 4, aksi == null ? 12 : 2),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted))),
          Text(nilai, style: const TextStyle(fontWeight: FontWeight.w700)),
          ?aksi,
        ]),
      );
}

class _BarisMutasi extends StatelessWidget {
  const _BarisMutasi({required this.m, required this.satuan});
  final Map<String, dynamic> m;
  final String satuan;

  static const _gaya = {
    'masuk': ('Barang masuk', Icons.download_rounded, Color(0xFFDCFCE7), Color(0xFF15803D)),
    'muat': ('Dimuat ke mobil', Icons.local_shipping_outlined, Color(0xFFEDE9FE), Color(0xFF6D28D9)),
    'batal_muat': ('Batal dimuat', Icons.undo_rounded, Color(0xFFE0F2FE), Color(0xFF0369A1)),
    'sisa_kembali': ('Sisa kembali', Icons.assignment_return_outlined, Color(0xFFDBEAFE), Color(0xFF1E40AF)),
    'penyesuaian': ('Penyesuaian', Icons.tune_rounded, Color(0xFFFEF3C7), Color(0xFFB45309)),
  };

  @override
  Widget build(BuildContext context) {
    final (label, icon, bg, fg) =
        _gaya[m['jenis']] ?? ('Mutasi', Icons.swap_vert_rounded, const Color(0xFFF1F5F9), AppColors.muted);
    // Arah dilihat dari stok sebelum → sesudah, supaya benar walau jumlah disimpan tanpa tanda
    final beda = toDouble(m['stok_sesudah']) - toDouble(m['stok_sebelum']);
    final plus = beda >= 0;
    final waktu = DateTime.tryParse((m['waktu'] as String?) ?? '')?.toLocal();
    final jam = waktu == null ? '' : ' ${waktu.hour.toString().padLeft(2, '0')}:${waktu.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: fg, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            if ((m['keterangan'] as String?)?.isNotEmpty == true)
              Text(m['keterangan'] as String, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 2),
            Text('${tanggalSingkat(m['waktu'] as String?)}$jam · ${m['oleh'] ?? '-'}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${plus ? '+' : '−'}${angka(beda.abs())}',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: plus ? AppColors.aman : AppColors.habis)),
          Text('jadi ${angka(toDouble(m['stok_sesudah']))} $satuan',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ]),
    );
  }
}
