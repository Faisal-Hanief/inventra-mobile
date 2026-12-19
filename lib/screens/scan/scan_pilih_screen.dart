import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../state/auth_provider.dart';
import '../../widgets/common.dart';

/// Tombol Scan di tengah navigasi: pilih jenis dokumen yang akan dibaca AI.
class ScanPilihScreen extends StatelessWidget {
  const ScanPilihScreen({super.key});

  Future<void> _nota(BuildContext context) async {
    try {
      final res = await Api.instance.get('/perjalanan', query: {'status': 'berjalan'}) as Map<String, dynamic>;
      final list = (res['data'] as List).cast<Map<String, dynamic>>();
      if (!context.mounted) return;
      if (list.isEmpty) {
        tampilPesan(context, 'Tidak ada perjalanan yang sedang di jalan. Nota dicatat per perjalanan.', error: true);
        return;
      }
      var p = list.first;
      if (list.length > 1) {
        final dipilih = await showModalBottomSheet<Map<String, dynamic>>(
          context: context,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          builder: (ctx) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Nota untuk perjalanan mana?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              for (final x in list)
                ListTile(
                  leading: const Icon(Icons.local_shipping_outlined),
                  title: Text(namaRute(x['rute'] as Map<String, dynamic>)),
                  subtitle: Text('${x['penjualan_count'] ?? 0} nota'),
                  onTap: () => Navigator.pop(ctx, x),
                ),
              const SizedBox(height: 12),
            ]),
          ),
        );
        if (dipilih == null) return;
        p = dipilih;
      }
      if (context.mounted) context.pushReplacement('/pj/${p['id']}/penjualan?scan=1');
    } on ApiException catch (e) {
      if (context.mounted) tampilPesan(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pemilik = context.watch<AuthProvider>().user!.isPemilik;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan dokumen AI')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('AI membaca foto dokumen lalu mengisi form. Kamu tetap memeriksa sebelum menyimpan.',
            style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        _Pilihan(
          ikon: Icons.local_shipping_outlined,
          judul: 'Surat jalan',
          isi: 'Untuk mencatat barang masuk ke gudang.',
          onTap: () => context.pushReplacement('/barang-masuk?scan=1'),
        ),
        if (pemilik)
          _Pilihan(
            ikon: Icons.receipt_long_outlined,
            judul: 'Nota penjualan',
            isi: 'Untuk mencatat penjualan ke toko pada perjalanan yang sedang berjalan.',
            onTap: () => _nota(context),
          ),
      ]),
    );
  }
}

class _Pilihan extends StatelessWidget {
  const _Pilihan({required this.ikon, required this.judul, required this.isi, required this.onTap});
  final IconData ikon;
  final String judul;
  final String isi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(gradient: AppColors.gradient, borderRadius: BorderRadius.circular(16)),
                  child: Icon(ikon, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(judul, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(isi, style: const TextStyle(color: AppColors.muted)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          ),
        ),
      );
}
