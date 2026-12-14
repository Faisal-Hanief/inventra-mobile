import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Catat sisa barang yang kembali ke gudang. Setelah disimpan, perjalanan selesai
/// dan sisa ditambahkan lagi ke stok gudang.
class CatatSisaScreen extends StatefulWidget {
  const CatatSisaScreen({super.key, required this.id});
  final int id;

  @override
  State<CatatSisaScreen> createState() => _CatatSisaScreenState();
}

class _CatatSisaScreenState extends State<CatatSisaScreen> {
  Map<String, dynamic>? _p;
  String? _error;
  final Map<int, TextEditingController> _isian = {};
  final _keterangan = TextEditingController();
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    for (final c in _isian.values) {
      c.dispose();
    }
    _keterangan.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      final data = await Api.instance.get('/perjalanan/${widget.id}') as Map<String, dynamic>;
      if (!mounted) return;
      for (final m in (data['muatan'] as List).cast<Map<String, dynamic>>()) {
        // Isi awal = perkiraan sisa (dimuat - terjual). Petugas tinggal mengoreksi jika beda.
        _isian.putIfAbsent(m['barang_id'] as int, () => TextEditingController(text: angkaIsian(toDouble(m['di_mobil']))));
      }
      setState(() {
        _p = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<Map<String, dynamic>> get _muatan => ((_p?['muatan'] as List?) ?? []).cast<Map<String, dynamic>>();

  /// Barang yang sisa dihitungnya beda dengan perkiraan.
  List<Map<String, dynamic>> get _beda => _muatan.where((m) {
        final c = _isian[m['barang_id']];
        return c != null && (bacaAngka(c.text) - toDouble(m['di_mobil'])).abs() > 0.001;
      }).toList();

  Future<void> _simpan() async {
    if (_beda.isNotEmpty && _keterangan.text.trim().isEmpty) {
      tampilPesan(context, 'Ada selisih. Isi keterangan dulu (mis. bonus ke toko, rusak, salah hitung).', error: true);
      return;
    }
    final ya = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Selesaikan perjalanan?'),
        content: const Text('Sisa akan dikembalikan ke stok gudang dan perjalanan ditandai selesai.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ya != true) return;

    setState(() => _menyimpan = true);
    try {
      await Api.instance.post('/perjalanan/${widget.id}/sisa', data: {
        'items': [
          for (final m in _muatan) {'barang_id': m['barang_id'], 'jumlah_sisa': bacaAngka(_isian[m['barang_id']]!.text)},
        ],
        if (_keterangan.text.trim().isNotEmpty) 'keterangan': _keterangan.text.trim(),
      });
      if (!mounted) return;
      tampilPesan(context, 'Sisa dicatat. Perjalanan selesai.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rute = _p?['rute'] as Map<String, dynamic>?;
    final beda = _beda;
    return Scaffold(
      appBar: AppBar(title: Text(rute == null ? 'Catat sisa' : 'Catat sisa · Rute ${rute['kode']}')),
      body: _p == null
          ? Center(child: _error != null ? PesanGagal(pesan: _error!, onUlang: _muat) : const CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 120), children: [
              const Text('Hitung barang yang kembali dari mobil. Angka awal adalah perkiraan sistem (dimuat − terjual).',
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              for (final m in _muatan)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: KartuPutih(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            'Dimuat ${angka(toDouble(m['jumlah_muat']))} · terjual ${angka(toDouble(m['terjual']))}'
                            ' · perkiraan ${angka(toDouble(m['di_mobil']))}',
                            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                          ),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _isian[m['barang_id']],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            suffixText: m['satuan'] as String?,
                            isDense: true,
                            fillColor: beda.contains(m) ? AppColors.menipisBg : null,
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              if (beda.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.menipisBg, borderRadius: BorderRadius.circular(16)),
                  child: Text('${beda.length} barang berbeda dari perkiraan. Keterangan wajib diisi.',
                      style: const TextStyle(color: AppColors.menipis, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _keterangan,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Keterangan selisih'),
                ),
              ],
            ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: TombolGradient(
            label: 'Simpan & selesaikan',
            icon: Icons.check_rounded,
            memuat: _menyimpan,
            onPressed: _p == null || _muatan.isEmpty ? null : _simpan,
          ),
        ),
      ),
    );
  }
}
