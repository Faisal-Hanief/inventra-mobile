import 'package:flutter_test/flutter_test.dart';
import 'package:inventra_mobile/core/format.dart';

void main() {
  test('format rupiah dan angka', () {
    expect(rupiah(1487200), 'Rp1.487.200');
    expect(angka(28.6), '28,6');
    expect(rupiahRingkas(52100000), 'Rp52,1 jt');
  });
}
