import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_shell.dart';

/// Daftar perjalanan per rute (persiapan, di jalan, selesai) + tombol buat perjalanan baru.
class PerjalananScreen extends StatefulWidget {
  const PerjalananScreen({super.key});

  @override
  State<PerjalananScreen> createState() => _PerjalananScreenState();
}

class _PerjalananScreenState extends State<PerjalananScreen> {
  static const _filter = {'aktif': 'Aktif', 'selesai': 'Selesai'};
  String _tab = 'aktif';
  List<Map<String, dynamic>> _data = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    sinyalTab.addListener(_tabDibuka);
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final res = await Api.instance.get('/perjalanan', query: {if (_tab == 'selesai') 'status': 'selesai'}) as Map<String, dynamic>;
      var list = (res['data'] as List).cast<Map<String, dynamic>>();
      if (_tab == 'aktif') list = list.where((p) => p['status'] != 'selesai').toList();
      if (!mounted) return;
      setState(() {
        _data = list;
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

  Future<void> _buka(int id) async {
    await context.push('/pj/$id');
    _muat();
  }

  Future<void> _buat() async {
    final List rute;
    try {
      rute = await Api.instance.get('/rute') as List;
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
      return;
    }
    if (!mounted) return;

    final dipilih = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 22, 24, 4),
            child: Text('Buat perjalanan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 10),
            child: Text('Pilih rute yang akan dimuat', style: TextStyle(color: AppColors.muted)),
          ),
          for (final r in rute.cast<Map<String, dynamic>>())
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: _BadgeRute(r['kode'] as String),
              title: Text(namaRute(r), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${r['customer_count'] ?? 0} toko'),
              onTap: () => Navigator.pop(ctx, r),
            ),
          const SizedBox(height: 12),
        ]),
      ),
    );
    if (dipilih == null || !mounted) return;

    try {
      final p = await Api.instance.post('/perjalanan', data: {
        'rute_id': dipilih['id'],
        'tanggal_rencana': DateTime.now().toIso8601String().substring(0, 10),
      }) as Map<String, dynamic>;
      if (mounted) await _buka(p['id'] as int);
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  void _tabDibuka() {
    if (sinyalTab.index == 2 && mounted) _muat();
  }

  @override
  void dispose() {
    sinyalTab.removeListener(_tabDibuka);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(padding: EdgeInsets.zero, children: [
          GradientHeader(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Perjalanan', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                    SizedBox(height: 4),
                    Text('Muatan, penjualan, dan sisa per rute', style: TextStyle(color: Color(0xCCFFFFFF))),
                  ]),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
                  onPressed: _buat,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Buat', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                for (final e in _filter.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChipFilter(
                      label: e.value,
                      aktif: _tab == e.key,
                      onTap: () {
                        setState(() => _tab = e.key);
                        _muat();
                      },
                    ),
                  ),
              ]),
            ]),
          ),
          if (_memuat && _data.isEmpty)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            PesanGagal(pesan: _error!, onUlang: _muat)
          else if (_data.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Column(children: [
                const Icon(Icons.local_shipping_outlined, size: 56, color: AppColors.muted),
                const SizedBox(height: 12),
                Text(
                  _tab == 'aktif' ? 'Belum ada perjalanan aktif.\nTekan "Buat" untuk mulai memuat barang.' : 'Belum ada perjalanan selesai.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              child: Column(children: [
                for (final p in _data)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: _KartuPerjalanan(p: p, onTap: () => _buka(p['id'] as int))),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _KartuPerjalanan extends StatelessWidget {
  const _KartuPerjalanan({required this.p, required this.onTap});
  final Map<String, dynamic> p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rute = p['rute'] as Map<String, dynamic>;
    final status = p['status'] as String;
    final tanggal = switch (status) {
      'persiapan' => 'Rencana ${tanggalSingkat(p['tanggal_rencana'] as String?)}',
      'berjalan' => 'Berangkat ${tanggalSingkat(p['tanggal_berangkat'] as String?)}',
      _ => 'Kembali ${tanggalSingkat(p['tanggal_kembali'] as String?)}',
    };
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), boxShadow: cardShadow),
          child: Row(children: [
            _BadgeRute(rute['kode'] as String),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(namaRute(rute), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 4),
                Text(tanggal, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 2),
                Text('${p['muatan_count'] ?? 0} barang dimuat · ${p['penjualan_count'] ?? 0} nota',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ]),
            ),
            StatusPerjalanan(status),
          ]),
        ),
      ),
    );
  }
}

class _BadgeRute extends StatelessWidget {
  const _BadgeRute(this.kode);
  final String kode;

  @override
  Widget build(BuildContext context) => Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(gradient: AppColors.gradient, borderRadius: BorderRadius.circular(16)),
        child: Text(kode, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
      );
}
