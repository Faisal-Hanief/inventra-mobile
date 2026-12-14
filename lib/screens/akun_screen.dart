import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../state/auth_provider.dart';
import '../widgets/common.dart';

class AkunScreen extends StatelessWidget {
  const AkunScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    final inisial = user.name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0].toUpperCase()).join();

    return ListView(padding: const EdgeInsets.only(bottom: 120), children: [
      const GradientHeader(
        paddingBawah: 84,
        child: Center(child: Text('Akun', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800))),
      ),
      Transform.translate(
        offset: const Offset(0, -64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            KartuPutih(
              child: Row(children: [
                Container(
                  width: 60,
                  height: 60,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: AppColors.gradient, borderRadius: BorderRadius.circular(20)),
                  child: Text(inisial, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(user.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('@${user.username}', style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(999)),
                      child: Text(user.labelPeran,
                          style: const TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            KartuPutih(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.dns_outlined, color: AppColors.blue),
                  title: const Text('Alamat server', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(Api.instance.baseUrl),
                ),
                const ListTile(
                  leading: Icon(Icons.info_outline, color: AppColors.aman),
                  title: Text('Tentang INVENTRA', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: Text('v1.0', style: TextStyle(color: AppColors.muted)),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFECACA), width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () async {
                  final ya = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Keluar dari akun?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Keluar')),
                      ],
                    ),
                  );
                  if (ya == true && context.mounted) await context.read<AuthProvider>().logout();
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Keluar', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 10),
            const Text('Akun baru dan reset kata sandi dibuat pemilik lewat INVENTRA Web.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
      ),
    ]);
  }
}
