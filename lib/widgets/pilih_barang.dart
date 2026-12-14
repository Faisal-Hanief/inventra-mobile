import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../screens/scan_qr_screen.dart';
import 'common.dart';

/// Lembar bawah untuk memilih barang: cari nama/kode atau scan QR.
/// Mengembalikan Map barang (bentuk BarangResource) atau null.
Future<Map<String, dynamic>?> pilihBarang(BuildContext context, {Set<int> sembunyikan = const {}}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _PilihBarang(sembunyikan: sembunyikan),
  );
}

class _PilihBarang extends StatefulWidget {
  const _PilihBarang({required this.sembunyikan});
  final Set<int> sembunyikan;

  @override
  State<_PilihBarang> createState() => _PilihBarangState();
}

class _PilihBarangState extends State<_PilihBarang> {
  final _cari = TextEditingController();
  Timer? _jeda;
  List<Map<String, dynamic>> _barang = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _jeda?.cancel();
    _cari.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final data = await Api.instance.get('/barang', query: {
        if (_cari.text.trim().isNotEmpty) 'search': _cari.text.trim(),
      }) as List;
      if (!mounted) return;
      setState(() {
        _barang = data.cast<Map<String, dynamic>>().where((b) => !widget.sembunyikan.contains(b['id'])).toList();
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

  Future<void> _scan() async {
    final kode = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const ScanQrScreen()));
    if (kode == null || !mounted) return;
    try {
      final b = await Api.instance.get('/barang/kode/${Uri.encodeComponent(kode)}') as Map<String, dynamic>;
      if (mounted) Navigator.of(context).pop(b);
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(9))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              const Expanded(child: Text('Pilih barang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              FilledButton.tonalIcon(
                onPressed: _scan,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan QR'),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _cari,
              decoration: const InputDecoration(hintText: 'Cari nama atau kode barang', prefixIcon: Icon(Icons.search_rounded)),
              onChanged: (_) {
                _jeda?.cancel();
                _jeda = Timer(const Duration(milliseconds: 400), _muat);
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _memuat && _barang.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? PesanGagal(pesan: _error!, onUlang: _muat)
                    : _barang.isEmpty
                        ? const Center(child: Text('Barang tidak ditemukan', style: TextStyle(color: AppColors.muted)))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                            itemCount: _barang.length,
                            separatorBuilder: (_, _) => const Divider(height: 1, indent: 16, endIndent: 16),
                            itemBuilder: (_, i) {
                              final b = _barang[i];
                              return ListTile(
                                onTap: () => Navigator.of(context).pop(b),
                                title: Text(b['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${b['kode_barang']} · stok ${angka(toDouble(b['stok']))} ${b['satuan'] ?? ''}'),
                                trailing: StatusPill(b['status_stok'] as String? ?? 'aman'),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}
