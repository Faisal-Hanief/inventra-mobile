import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Logo INVENTRA: kotak barang dilihat dari atas + batang "I".
class InventraLogo extends StatelessWidget {
  const InventraLogo({super.key, this.size = 24, this.putih = false});

  final double size;
  final bool putih;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter(putih));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.putih);
  final bool putih;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    Path poly(List<double> p) {
      final path = Path()..moveTo(p[0] * s, p[1] * s);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i] * s, p[i + 1] * s);
      }
      return path..close();
    }

    Paint warna(Color c, [double opacity = 1]) => Paint()..color = c.withValues(alpha: opacity);
    final atas = putih ? warna(Colors.white) : warna(AppColors.sky);
    final kiri = putih ? warna(Colors.white, .55) : warna(AppColors.navy);
    final kanan = putih ? warna(Colors.white, .8) : warna(AppColors.blue);
    final batang = putih ? warna(Colors.white) : warna(AppColors.navy);

    canvas.drawPath(poly([12, 2, 17, 4.6, 12, 7.2, 7, 4.6]), atas);
    canvas.drawPath(poly([7, 4.6, 12, 7.2, 12, 8.6, 7, 6]), kiri);
    canvas.drawPath(poly([17, 4.6, 12, 7.2, 12, 8.6, 17, 6]), kanan);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(9.5 * s, 10.5 * s, 5 * s, 11.5 * s), Radius.circular(2.5 * s)),
      batang,
    );
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.putih != putih;
}

/// Logo di kotak putih bersudut bulat, dipakai di header.
class LogoTile extends StatelessWidget {
  const LogoTile({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * .3)),
        alignment: Alignment.center,
        child: InventraLogo(size: size * .63),
      );
}
