import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Header bergradient dengan lingkaran hiasan, seperti di mockup.
class GradientHeader extends StatelessWidget {
  const GradientHeader({super.key, required this.child, this.paddingBawah = 24});

  final Widget child;
  final double paddingBawah;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(top: -90, right: -70, child: _lingkaran(240, .08)),
          Positioned(bottom: -40, left: -30, child: _lingkaran(140, .07)),
          SafeArea(
            bottom: false,
            child: Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, paddingBawah), child: child),
          ),
        ],
      ),
    );
  }

  Widget _lingkaran(double d, double a) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: a)),
      );
}

/// Kartu putih standar.
class KartuPutih extends StatelessWidget {
  const KartuPutih({super.key, required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: cardShadow),
        child: child,
      );
}

/// Label status stok: aman / menipis / habis.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (status) {
      'habis' => (AppColors.habisBg, AppColors.habis, 'Habis'),
      'menipis' => (AppColors.menipisBg, AppColors.menipis, 'Menipis'),
      _ => (AppColors.amanBg, AppColors.aman, 'Aman'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

/// Tombol utama bergradient.
class TombolGradient extends StatelessWidget {
  const TombolGradient({super.key, required this.label, required this.onPressed, this.memuat = false, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final bool memuat;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? .6 : 1,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x592563EB), blurRadius: 22, offset: Offset(0, 10))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: memuat ? null : onPressed,
            child: Center(
              child: memuat
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                      if (icon != null) ...[const SizedBox(width: 8), Icon(icon, color: Colors.white, size: 20)],
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tampilan saat gagal memuat data, dengan tombol coba lagi.
class PesanGagal extends StatelessWidget {
  const PesanGagal({super.key, required this.pesan, required this.onUlang});
  final String pesan;
  final VoidCallback onUlang;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.muted),
          const SizedBox(height: 12),
          Text(pesan, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onUlang, child: const Text('Coba lagi')),
        ]),
      );
}

/// Layar sementara untuk fitur tahap berikutnya.
class SegeraHadir extends StatelessWidget {
  const SegeraHadir({super.key, required this.judul});
  final String judul;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(judul)),
        body: const Center(
          child: Text('Fitur ini dibuat di tahap berikutnya.', style: TextStyle(color: AppColors.muted)),
        ),
      );
}

void tampilPesan(BuildContext context, String pesan, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(pesan),
    backgroundColor: error ? AppColors.habis : AppColors.text,
    behavior: SnackBarBehavior.floating,
  ));
}

/// Chip filter di atas header gradient (teks tetap terbaca saat tidak aktif).
class ChipFilter extends StatelessWidget {
  const ChipFilter({super.key, required this.label, required this.aktif, required this.onTap});
  final String label;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: aktif ? Colors.white : Colors.white.withValues(alpha: .14),
      shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: aktif ? 1 : .4))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(label,
              style: TextStyle(fontWeight: FontWeight.w700, color: aktif ? AppColors.navy : Colors.white)),
        ),
      ),
    );
  }
}

/// Label status perjalanan: persiapan / berjalan / selesai.
class StatusPerjalanan extends StatelessWidget {
  const StatusPerjalanan(this.status, {super.key, this.diAtasGradient = false});
  final String status;
  final bool diAtasGradient;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (status) {
      'persiapan' => (AppColors.menipisBg, AppColors.menipis, 'Persiapan'),
      'berjalan' => (const Color(0xFFDBEAFE), AppColors.blue, 'Di jalan'),
      _ => (AppColors.amanBg, AppColors.aman, 'Selesai'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: diAtasGradient ? Colors.white : bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

/// Judul kecil antar bagian.
class JudulBagian extends StatelessWidget {
  const JudulBagian(this.teks, {super.key, this.aksi});
  final String teks;
  final Widget? aksi;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(children: [
          Expanded(child: Text(teks, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          ?aksi,
        ]),
      );
}

/// Kolom isian angka (boleh desimal, mis. 12,5 kg).
class IsianAngka extends StatelessWidget {
  const IsianAngka({super.key, required this.controller, required this.label, this.akhiran, this.autofocus = false});
  final TextEditingController controller;
  final String label;
  final String? akhiran;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, suffixText: akhiran),
      );
}

/// "12,5" atau "12.5" -> 12.5 ; kosong -> 0
double bacaAngka(String teks) => double.tryParse(teks.trim().replaceAll(',', '.')) ?? 0;

/// Angka untuk isi awal kolom isian (tanpa pemisah ribuan): 1200 -> "1200", 12.5 -> "12,5"
String angkaIsian(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ',');

/// Tanggal singkat: 14 Des 2026
String tanggalSingkat(String? iso) {
  if (iso == null) return '-';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '-';
  const bln = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  return '${d.day} ${bln[d.month - 1]} ${d.year}';
}

/// "Rute A" atau "Rute A · Way Halim" (nama tidak diulang jika sama dengan kode).
String namaRute(Map<String, dynamic> rute) {
  final kode = 'Rute ${rute['kode']}';
  final nama = (rute['nama'] as String?)?.trim() ?? '';
  return nama.isEmpty || nama.toLowerCase() == kode.toLowerCase() ? kode : '$kode · $nama';
}
