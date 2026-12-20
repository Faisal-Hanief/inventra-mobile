import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/auth_provider.dart';
import '../../widgets/bagikan_nota.dart';
import '../../widgets/common.dart';

/// Detail satu perjalanan: muatan, toko di rute, dan tombol sesuai status.
class DetailPerjalananScreen extends StatefulWidget {
  const DetailPerjalananScreen({super.key, required this.id});
  final int id;

  @override
  State<DetailPerjalananScreen> createState() => _DetailPerjalananScreenState();
}

class _DetailPerjalananScreenState extends State<DetailPerjalananScreen> {
  Map<String, dynamic>? _p;
  List<Map<String, dynamic>> _nota = [];
  String? _error;
  bool _proses = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final pemilik = context.read<AuthProvider>().user!.isPemilik;
      final data = await Api.instance.get('/perjalanan/${widget.id}') as Map<String, dynamic>;
      final nota = pemilik
          ? (await Api.instance.get('/perjalanan/${widget.id}/penjualan') as List).cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _p = data;
        _nota = nota;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _ke(String sub) async {
    final hasil = await context.push('/pj/${widget.id}/$sub');
    _muat();
    // Baru saja mencatat penjualan: tawarkan kirim nota ke toko.
    if (hasil is Map && hasil['id'] != null && mounted) {
      final no = hasil['no_penjualan'].toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 8),
        content: Text('Nota $no tersimpan · ${rupiah(toDouble(hasil['total']))}'),
        action: SnackBarAction(
          label: 'Bagikan',
          onPressed: () => bagikanNota(context, id: hasil['id'] as int, noNota: no),
        ),
      ));
    }
  }

  Future<void> _berangkat() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Berangkat sekarang?'),
        content: const Text('Setelah berangkat, muatan dikunci dan tidak bisa diubah lagi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Berangkat')),
        ],
      ),
    );
    if (ya != true) return;
    setState(() => _proses = true);
    try {
      await Api.instance.patch('/perjalanan/${widget.id}/berangkat');
      if (mounted) tampilPesan(context, 'Perjalanan berangkat. Muatan dikunci.');
      await _muat();
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _error != null ? PesanGagal(pesan: _error!, onUlang: _muat) : const CircularProgressIndicator(),
        ),
      );
    }

    final user = context.watch<AuthProvider>().user!;
    final rute = p['rute'] as Map<String, dynamic>;
    final status = p['status'] as String;
    final muatan = (p['muatan'] as List).cast<Map<String, dynamic>>();
    final toko = (p['toko'] as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => ((a['urutan'] ?? 999) as int).compareTo((b['urutan'] ?? 999) as int));
    final totalMuat = muatan.length;
    final tokoSelesai = toko.where((t) => t['sudah_dicatat'] == true).length;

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
                StatusPerjalanan(status, diAtasGradient: true),
              ]),
              const SizedBox(height: 14),
              Text(namaRute(rute),
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                switch (status) {
                  'persiapan' => 'Rencana berangkat ${tanggalSingkat(p['tanggal_rencana'] as String?)}',
                  'berjalan' => 'Berangkat ${tanggalSingkat(p['tanggal_berangkat'] as String?)}',
                  _ => 'Selesai ${tanggalSingkat(p['tanggal_kembali'] as String?)}',
                },
                style: const TextStyle(color: Color(0xCCFFFFFF)),
              ),
              const SizedBox(height: 18),
              Row(children: [
                _Angka(label: 'Barang dimuat', nilai: '$totalMuat jenis'),
                _Angka(label: 'Toko dicatat', nilai: '$tokoSelesai/${toko.length}'),
                if (user.isPemilik) _Angka(label: 'Nilai nota', nilai: rupiahRingkas(toDouble(p['nilai_nota']))),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              JudulBagian(
                'Muatan',
                aksi: status == 'persiapan'
                    ? TextButton.icon(
                        onPressed: () => _ke('muatan'),
                        icon: const Icon(Icons.edit_rounded, size: 18),
                        label: const Text('Atur'),
                      )
                    : null,
              ),
              if (muatan.isEmpty)
                const KartuPutih(
                  child: Text('Belum ada barang yang dimuat.', style: TextStyle(color: AppColors.muted)),
                )
              else
                KartuPutih(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    for (var i = 0; i < muatan.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 18, endIndent: 18),
                      _BarisMuatan(m: muatan[i], status: status),
                    ],
                  ]),
                ),
              JudulBagian(
                'Toko di rute ini',
                aksi: TextButton.icon(
                  onPressed: () => _ke('peta'),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('Peta'),
                ),
              ),
              if (toko.isEmpty)
                const KartuPutih(child: Text('Belum ada toko di rute ini.', style: TextStyle(color: AppColors.muted)))
              else
                KartuPutih(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    for (var i = 0; i < toko.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 18, endIndent: 18),
                      ListTile(
                        onTap: status == 'berjalan' && user.isPemilik && toko[i]['sudah_dicatat'] != true
                            ? () => _ke('penjualan?toko=${toko[i]['id']}')
                            : null,
                        leading: CircleAvatar(
                          backgroundColor: toko[i]['sudah_dicatat'] == true ? AppColors.amanBg : AppColors.bg,
                          foregroundColor: toko[i]['sudah_dicatat'] == true ? AppColors.aman : AppColors.navy,
                          child: toko[i]['sudah_dicatat'] == true
                              ? const Icon(Icons.check_rounded)
                              : Text('${toko[i]['urutan'] ?? i + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        title: Text(toko[i]['nama_toko'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text((toko[i]['daerah'] as String?) ?? '-'),
                        trailing: toko[i]['sudah_dicatat'] == true
                            ? const Text('Sudah', style: TextStyle(color: AppColors.aman, fontWeight: FontWeight.w700))
                            : status == 'berjalan' && user.isPemilik
                                ? const Icon(Icons.chevron_right_rounded, color: AppColors.muted)
                                : null,
                      ),
                    ],
                  ]),
                ),
              if (user.isPemilik && _nota.isNotEmpty) ...[
                const JudulBagian('Nota penjualan'),
                KartuPutih(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    for (var i = 0; i < _nota.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 18, endIndent: 18),
                      _BarisNota(n: _nota[i]),
                    ],
                  ]),
                ),
              ],
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: _tombolBawah(status, user.isPemilik, muatan.isNotEmpty),
    );
  }

  Widget? _tombolBawah(String status, bool pemilik, bool adaMuatan) {
    final List<Widget> tombol = switch (status) {
      'persiapan' => [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () => _ke('muatan'),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Atur muatan'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TombolGradient(
              label: 'Berangkat',
              icon: Icons.local_shipping_rounded,
              memuat: _proses,
              onPressed: adaMuatan ? _berangkat : null,
            ),
          ),
        ],
      'berjalan' => [
          if (pemilik) ...[
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: () => _ke('penjualan'),
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('Catat penjualan'),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(child: TombolGradient(label: 'Catat sisa', icon: Icons.assignment_return_rounded, onPressed: () => _ke('sisa'))),
        ],
      _ => [],
    };
    if (tombol.isEmpty) return null;
    return SafeArea(
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: Row(children: tombol)),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({required this.label, required this.nilai});
  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nilai, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12)),
        ]),
      );
}

class _BarisMuatan extends StatelessWidget {
  const _BarisMuatan({required this.m, required this.status});
  final Map<String, dynamic> m;
  final String status;

  @override
  Widget build(BuildContext context) {
    final sat = (m['satuan'] as String?) ?? '';
    final String ket = switch (status) {
      'persiapan' =>
        'Pesanan ${angka(toDouble(m['jumlah_pesanan']))} + cadangan ${angka(toDouble(m['jumlah_cadangan']))}',
      'berjalan' => 'Terjual ${angka(toDouble(m['terjual']))} · di mobil ${angka(toDouble(m['di_mobil']))}',
      _ => 'Terjual ${angka(toDouble(m['terjual']))} · sisa kembali ${angka(toDouble(m['jumlah_sisa']))}',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(ket, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ]),
        ),
        Text('${angka(toDouble(m['jumlah_muat']))} $sat',
            style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
      ]),
    );
  }
}

/// Satu nota di detail perjalanan, dengan tombol bagikan PDF.
class _BarisNota extends StatelessWidget {
  const _BarisNota({required this.n});
  final Map<String, dynamic> n;

  @override
  Widget build(BuildContext context) {
    final tempo = n['metode_bayar'] == 'tempo';
    final toko = (n['customer'] as Map<String, dynamic>?)?['nama_toko'] as String?;
    final no = n['no_penjualan'].toString();
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: tempo ? AppColors.habisBg : AppColors.amanBg,
        foregroundColor: tempo ? AppColors.habis : AppColors.aman,
        child: const Icon(Icons.receipt_long_rounded, size: 20),
      ),
      title: Text(toko ?? 'Toko tidak tercatat', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('$no · ${tempo ? 'Tempo' : 'Cash'} · ${rupiah(toDouble(n['total']))}'),
      trailing: IconButton(
        tooltip: 'Bagikan nota',
        icon: const Icon(Icons.share_rounded, color: AppColors.blue),
        onPressed: () => bagikanNota(context, id: n['id'] as int, noNota: no, toko: toko),
      ),
    );
  }
}
