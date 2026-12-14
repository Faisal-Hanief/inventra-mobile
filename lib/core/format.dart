import 'package:intl/intl.dart';

final _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
final _angka = NumberFormat('#,##0.##', 'id_ID');

/// Rp1.487.200
String rupiah(num nilai) => _rupiah.format(nilai);

/// Rp52,1 jt / Rp528 jt / Rp950 rb
String rupiahRingkas(num nilai) {
  if (nilai >= 1000000) {
    final jt = nilai / 1000000;
    return 'Rp${_angka.format(jt >= 100 ? jt.round() : (jt * 10).round() / 10)} jt';
  }
  if (nilai >= 1000) return 'Rp${_angka.format((nilai / 1000).round())} rb';
  return rupiah(nilai);
}

/// 28,6 / 130
String angka(num nilai) => _angka.format(nilai);

double toDouble(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
