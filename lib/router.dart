import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/akun_screen.dart';
import 'screens/barang_masuk/barang_masuk_screen.dart';
import 'screens/detail_barang_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifikasi_screen.dart';
import 'screens/perjalanan/catat_penjualan_screen.dart';
import 'screens/perjalanan/catat_sisa_screen.dart';
import 'screens/perjalanan/detail_perjalanan_screen.dart';
import 'screens/perjalanan/form_muatan_screen.dart';
import 'screens/perjalanan/perjalanan_screen.dart';
import 'screens/perjalanan/peta_rute_screen.dart';
import 'screens/scan/scan_pilih_screen.dart';
import 'screens/stok_screen.dart';
import 'state/auth_provider.dart';
import 'widgets/nav_shell.dart';

GoRouter buatRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/beranda',
    refreshListenable: auth,
    redirect: (context, state) {
      if (auth.memuat) return null;
      final diLogin = state.matchedLocation == '/login';
      if (!auth.masuk) return diLogin ? null : '/login';
      if (diLogin) return '/beranda';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => NavShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/beranda', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/stok', builder: (_, _) => const StokScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/perjalanan', builder: (_, _) => const PerjalananScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/akun', builder: (_, _) => const AkunScreen())]),
        ],
      ),
      // Layar di luar navigasi bawah
      GoRoute(path: '/stok-perlu', builder: (_, _) => const StokScreen(awalFilter: 'perlu', denganKembali: true)),
      GoRoute(path: '/scan', builder: (_, _) => const ScanPilihScreen()),
      GoRoute(path: '/pj/:id', builder: (_, s) => DetailPerjalananScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/pj/:id/muatan', builder: (_, s) => FormMuatanScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/pj/:id/peta', builder: (_, s) => PetaRuteScreen(perjalananId: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/pj/:id/sisa', builder: (_, s) => CatatSisaScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(
        path: '/pj/:id/penjualan',
        builder: (_, s) => CatatPenjualanScreen(
          id: int.parse(s.pathParameters['id']!),
          tokoId: int.tryParse(s.uri.queryParameters['toko'] ?? ''),
          autoScan: s.uri.queryParameters['scan'] == '1',
        ),
      ),
      GoRoute(path: '/barang/:id', builder: (_, s) => DetailBarangScreen(id: int.parse(s.pathParameters['id']!))),
      GoRoute(path: '/notifikasi', builder: (_, _) => const NotifikasiScreen()),
      GoRoute(
        path: '/barang-masuk',
        builder: (_, s) => BarangMasukScreen(autoScan: s.uri.queryParameters['scan'] == '1'),
      ),
    ],
  );
}

/// Layar pembuka saat token sedang dicek.
class LayarMemuat extends StatelessWidget {
  const LayarMemuat({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
