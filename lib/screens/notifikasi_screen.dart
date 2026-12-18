import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/auth_provider.dart';
import '../widgets/common.dart';

/// Pusat notifikasi: stok habis/menipis, barang masuk yang selisih (14 hari),
/// dan perjalanan yang sedang berjalan. Data diambil langsung dari server saat dibuka.
class NotifikasiScreen extends StatefulWidget {
  const NotifikasiScreen({super.key});

  @override
  State<NotifikasiScreen> createState() => _NotifikasiScreenState();
}

class _NotifikasiScreenState extends State<NotifikasiScreen> {
  List<Map<String, dynamic>> _stok = [];
  List<Map<String, dynamic>> _selisih = [];
  List<Map<String, dynamic>> _jalan = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final dari = DateTime.now().subtract(const Duration(days: 14)).toIso8601String().substring(0, 10);
      final hasil = await Future.wait([
        Api.instance.get('/barang', query: {'status': 'perlu'}),
        Api.instance.get('/barang-masuk', query: {'selisih': 1, 'dari': dari}),
        Api.instance.get('/perjalanan', query: {'status': 'berjalan'}),
      ]);
      if (!mounted) return;
      final stok = (hasil[0] as List).cast<Map<String, dynamic>>()
        ..sort((a, b) => toDouble(a['stok']).compareTo(toDouble(b['stok']))); // habis di atas
      setState(() {
        _stok = stok;
        _selisih = ((hasil[1] as Map)['data'] as List).cast<Map<String, dynamic>>();
        _jalan = ((hasil[2] as Map)['data'] as List).cast<Map<String, dynamic>>();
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

  Future<void> _ke(String rute) async {
    await context.push(rute);
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    final pemilik = context.watch<AuthProvider>().user!.isPemilik;
    final kosong = _stok.isEmpty && _selisih.isEmpty && _jalan.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat && kosong
            ? ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())])
            : _error != null
                ? ListView(children: [PesanGagal(pesan: _error!, onUlang: _muat)])
                : kosong
                    ? ListView(children: const [_SemuaAman()])
                    : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 40), children: [
                        if (_stok.isNotEmpty) ...[
                          JudulBagian('Stok perlu diisi', aksi: _Jumlah(_stok.length, AppColors.habis)),
                          _Grup(children: [
                            for (final b in _stok)
                              _Item(
                                ikon: Icons.inventory_2_outlined,
                                warna: b['status_stok'] == 'habis' ? AppColors.habis : AppColors.menipis,
                                latar: b['status_stok'] == 'habis' ? AppColors.habisBg : AppColors.menipisBg,
                                judul: '${b['nama']} ${b['status_stok'] == 'habis' ? 'habis' : 'menipis'}',
                                isi: 'Sisa ${angka(toDouble(b['stok']))} ${b['satuan'] ?? ''}'
                                    ' · minimum ${angka(toDouble(b['stok_minimum']))}',
                                onTap: () => _ke('/barang/${b['id']}'),
                              ),
                          ]),
                        ],
                        if (_selisih.isNotEmpty) ...[
                          JudulBagian('Barang masuk tidak sesuai surat jalan', aksi: _Jumlah(_selisih.length, AppColors.menipis)),
                          _Grup(children: [
                            for (final m in _selisih)
                              _Item(
                                ikon: Icons.difference_outlined,
                                warna: AppColors.menipis,
                                latar: AppColors.menipisBg,
                                judul: '${m['no_masuk'] ?? 'Barang masuk'} ada selisih',
                                isi: '${m['distributor']?['nama'] ?? 'Tanpa distributor'}'
                                    ' · ${tanggalSingkat(m['tanggal_terima'] as String?)}'
                                    ' · diterima ${m['nama_penerima'] ?? m['penerima']?['name'] ?? '-'}',
                              ),
                          ]),
                        ],
                        if (_jalan.isNotEmpty) ...[
                          JudulBagian('Perjalanan sedang berjalan', aksi: _Jumlah(_jalan.length, AppColors.blue)),
                          _Grup(children: [
                            for (final p in _jalan)
                              _Item(
                                ikon: Icons.local_shipping_outlined,
                                warna: AppColors.blue,
                                latar: const Color(0xFFDBEAFE),
                                judul: '${namaRute(p['rute'] as Map<String, dynamic>)} di jalan',
                                isi: '${p['penjualan_count'] ?? 0} nota dicatat'
                                    '${pemilik ? '' : ' · catat sisa setelah mobil kembali'}',
                                onTap: () => _ke('/pj/${p['id']}'),
                              ),
                          ]),
                        ],
                      ]),
      ),
    );
  }
}

class _SemuaAman extends StatelessWidget {
  const _SemuaAman();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.fromLTRB(40, 120, 40, 40),
        child: Column(children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.amanBg,
            child: Icon(Icons.check_rounded, size: 40, color: AppColors.aman),
          ),
          SizedBox(height: 16),
          Text('Semua aman', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          SizedBox(height: 6),
          Text('Tidak ada stok yang perlu diisi dan tidak ada selisih barang masuk.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
        ]),
      );
}

class _Jumlah extends StatelessWidget {
  const _Jumlah(this.n, this.warna);
  final int n;
  final Color warna;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(999)),
        child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
      );
}

class _Grup extends StatelessWidget {
  const _Grup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => KartuPutih(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 70, endIndent: 16),
            children[i],
          ],
        ]),
      );
}

class _Item extends StatelessWidget {
  const _Item({
    required this.ikon,
    required this.warna,
    required this.latar,
    required this.judul,
    required this.isi,
    this.onTap,
  });
  final IconData ikon;
  final Color warna;
  final Color latar;
  final String judul;
  final String isi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(12)),
          child: Icon(ikon, color: warna, size: 20),
        ),
        title: Text(judul, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(isi),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
      );
}
