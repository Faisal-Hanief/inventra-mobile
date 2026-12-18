import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';

/// Sinyal "tab dibuka": layar tab memuat ulang datanya saat tab-nya dipilih lagi,
/// supaya angka (stok, notifikasi, omzet) selalu terbaru setelah pindah-pindah tab.
class SinyalTab extends ChangeNotifier {
  int index = 0;
  void buka(int i) {
    index = i;
    notifyListeners();
  }
}

final sinyalTab = SinyalTab();

/// Navigasi bawah melayang dengan tombol Scan AI di tengah.
class NavShell extends StatelessWidget {
  const NavShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(
            height: 84,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  height: 70,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 30, offset: Offset(0, 10))],
                  ),
                  child: Row(children: [
                    _item(0, Icons.home_rounded, 'Beranda'),
                    _item(1, Icons.inventory_2_outlined, 'Stok'),
                    const Expanded(child: SizedBox()),
                    _item(2, Icons.local_shipping_outlined, 'Perjalanan'),
                    _item(3, Icons.person_outline_rounded, 'Akun'),
                  ]),
                ),
                Positioned(
                  top: 0,
                  child: Semantics(
                    button: true,
                    label: 'Scan dokumen AI',
                    child: GestureDetector(
                      onTap: () => context.push('/scan'),
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          gradient: AppColors.gradient,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.bg, width: 4),
                          boxShadow: const [BoxShadow(color: Color(0x662563EB), blurRadius: 22, offset: Offset(0, 10))],
                        ),
                        child: const Icon(Icons.document_scanner_outlined, color: Colors.white, size: 26),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int index, IconData icon, String label) {
    final aktif = shell.currentIndex == index;
    final warna = aktif ? AppColors.navy : const Color(0xFF94A3B8);
    return Expanded(
      child: InkWell(
        onTap: () {
          shell.goBranch(index, initialLocation: index == shell.currentIndex);
          sinyalTab.buka(index);
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: warna, size: 24),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 11, color: warna, fontWeight: aktif ? FontWeight.w700 : FontWeight.w600)),
        ]),
      ),
    );
  }
}
