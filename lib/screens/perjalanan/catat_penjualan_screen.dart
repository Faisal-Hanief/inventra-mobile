import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Catat penjualan satu nota (khusus pemilik) dari barang yang ada di mobil.
/// Stok gudang tidak berubah di sini; yang dicek adalah sisa muatan di mobil.
class CatatPenjualanScreen extends StatefulWidget {
  const CatatPenjualanScreen({super.key, required this.id, this.tokoId});
  final int id;
  final int? tokoId;

  @override
  State<CatatPenjualanScreen> createState() => _CatatPenjualanScreenState();
}

class _Item {
  _Item(this.m, double harga)
      : jumlah = TextEditingController(),
        harga = TextEditingController(text: harga > 0 ? angkaIsian(harga) : '');
  final Map<String, dynamic> m;
  final TextEditingController jumlah;
  final TextEditingController harga;
  bool dicek = false;

  int get barangId => m['barang_id'] as int;
  double get diMobil => toDouble(m['di_mobil']);
  double get subtotal => bacaAngka(jumlah.text) * bacaAngka(harga.text);

  void dispose() {
    jumlah.dispose();
    harga.dispose();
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
    _muat();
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
    final pilihan = _diMobil;
    if (pilihan.isEmpty) {
      tampilPesan(context, 'Semua barang di mobil sudah ada di nota ini.');
      return;
    }
    final m = await showModalBottomSheet<Map<String, dynamic>>(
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
    if (m == null) return;
    setState(() => _item.add(_Item(m, toDouble(m['harga_jual']))));
  }

  String? _cek() {
    if (_item.isEmpty) return 'Tambahkan minimal satu barang.';
    for (final i in _item) {
      final j = bacaAngka(i.jumlah.text);
      if (j <= 0) return 'Isi jumlah ${i.m['nama']}.';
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
        'items': [
          for (final i in _item)
            {
              'barang_id': i.barangId,
              'jumlah': bacaAngka(i.jumlah.text),
              'harga_satuan': bacaAngka(i.harga.text),
              'sudah_dicek': i.dicek,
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
                onPressed: () => tampilPesan(context, 'Scan nota AI dibuat di tahap berikutnya'),
                icon: const Icon(Icons.document_scanner_outlined),
                label: const Text('Scan nota kuning (isi otomatis)'),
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
              if (_item.isEmpty)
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
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Row(children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: i.jumlah,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(labelText: 'Jumlah', suffixText: i.m['satuan'] as String?, isDense: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: i.harga,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Harga satuan', prefixText: 'Rp ', isDense: true),
                            ),
                          ),
                        ]),
                      ),
                      Row(children: [
                        Checkbox(value: i.dicek, onChanged: (v) => setState(() => i.dicek = v ?? false)),
                        const Expanded(child: Text('Sudah dicek (tanda X)', style: TextStyle(fontSize: 13))),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(rupiah(i.subtotal), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
                        ),
                      ]),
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
