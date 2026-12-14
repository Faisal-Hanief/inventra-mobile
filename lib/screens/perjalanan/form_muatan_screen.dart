import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/pilih_barang.dart';

/// Atur muatan saat persiapan: jumlah pesanan + cadangan per barang.
/// Setiap simpan langsung mengurangi/mengembalikan stok gudang (di server).
class FormMuatanScreen extends StatefulWidget {
  const FormMuatanScreen({super.key, required this.id});
  final int id;

  @override
  State<FormMuatanScreen> createState() => _FormMuatanScreenState();
}

class _FormMuatanScreenState extends State<FormMuatanScreen> {
  Map<String, dynamic>? _p;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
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

  List<Map<String, dynamic>> get _muatan => ((_p?['muatan'] as List?) ?? []).cast<Map<String, dynamic>>();

  Future<void> _tambah() async {
    final b = await pilihBarang(context, sembunyikan: _muatan.map((m) => m['barang_id'] as int).toSet());
    if (b == null || !mounted) return;
    await _ubah(
      barangId: b['id'] as int,
      nama: b['nama'] as String,
      satuan: b['satuan'] as String?,
      stokGudang: toDouble(b['stok']),
    );
  }

  /// Lembar isian pesanan + cadangan. [stokGudang] = stok saat ini (belum termasuk muatan lama).
  Future<void> _ubah({
    required int barangId,
    required String nama,
    String? satuan,
    double? stokGudang,
    double pesanan = 0,
    double cadangan = 0,
  }) async {
    final cPesanan = TextEditingController(text: pesanan > 0 ? angkaIsian(pesanan) : '');
    final cCadangan = TextEditingController(text: cadangan > 0 ? angkaIsian(cadangan) : '');
    final simpan = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 22, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(nama, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (stokGudang != null) ...[
            const SizedBox(height: 4),
            Text('Stok gudang: ${angka(stokGudang)} ${satuan ?? ''}', style: const TextStyle(color: AppColors.muted)),
          ],
          const SizedBox(height: 18),
          IsianAngka(controller: cPesanan, label: 'Jumlah pesanan', akhiran: satuan, autofocus: true),
          const SizedBox(height: 12),
          IsianAngka(controller: cCadangan, label: 'Cadangan (dibawa lebih)', akhiran: satuan),
          const SizedBox(height: 20),
          TombolGradient(label: 'Simpan muatan', onPressed: () => Navigator.pop(ctx, true)),
        ]),
      ),
    );
    if (simpan != true) return;

    final jp = bacaAngka(cPesanan.text);
    final jc = bacaAngka(cCadangan.text);
    if (jp + jc <= 0) {
      if (mounted) tampilPesan(context, 'Isi jumlah pesanan atau cadangan.', error: true);
      return;
    }
    try {
      await Api.instance.put('/perjalanan/${widget.id}/muatan/$barangId', data: {
        'jumlah_pesanan': jp,
        'jumlah_cadangan': jc,
      });
      if (mounted) tampilPesan(context, '$nama dimuat ${angka(jp + jc)} ${satuan ?? ''}');
      await _muat();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  Future<void> _hapus(Map<String, dynamic> m) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus dari muatan?'),
        content: Text('${m['nama']} (${angka(toDouble(m['jumlah_muat']))} ${m['satuan'] ?? ''}) dikembalikan ke stok gudang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.habis),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ya != true) return;
    try {
      await Api.instance.delete('/perjalanan/${widget.id}/muatan/${m['barang_id']}');
      if (mounted) tampilPesan(context, 'Dihapus, stok kembali ke gudang');
      await _muat();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rute = _p?['rute'] as Map<String, dynamic>?;
    return Scaffold(
      appBar: AppBar(title: Text(rute == null ? 'Muatan' : 'Muatan Rute ${rute['kode']}')),
      body: _p == null
          ? Center(child: _error != null ? PesanGagal(pesan: _error!, onUlang: _muat) : const CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _muat,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(16)),
                  child: const Row(children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.blue),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('Stok gudang langsung berkurang saat muatan disimpan, dan kembali jika muatan dihapus.',
                          style: TextStyle(color: AppColors.navy, fontSize: 13)),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (_muatan.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Belum ada barang. Tekan "Tambah barang".',
                        textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                  ),
                for (final m in _muatan)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: KartuPutih(
                      padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
                      child: Row(children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _ubah(
                              barangId: m['barang_id'] as int,
                              nama: m['nama'] as String,
                              satuan: m['satuan'] as String?,
                              pesanan: toDouble(m['jumlah_pesanan']),
                              cadangan: toDouble(m['jumlah_cadangan']),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(m['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(
                                'Pesanan ${angka(toDouble(m['jumlah_pesanan']))} + cadangan ${angka(toDouble(m['jumlah_cadangan']))}'
                                ' = ${angka(toDouble(m['jumlah_muat']))} ${m['satuan'] ?? ''}',
                                style: const TextStyle(color: AppColors.muted, fontSize: 13),
                              ),
                            ]),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus',
                          onPressed: () => _hapus(m),
                          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.habis),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: TombolGradient(label: 'Tambah barang', icon: Icons.add_rounded, onPressed: _p == null ? null : _tambah),
        ),
      ),
    );
  }
}
