import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Ambil foto dokumen lalu minta server membacanya dengan AI.
/// [jenis]: 'nota_penjualan' atau 'surat_jalan'.
/// Mengembalikan {ai_scan_id, jenis, hasil, saran} atau null bila batal/gagal.
Future<Map<String, dynamic>?> scanDokumen(
  BuildContext context, {
  required String jenis,
  int? perjalananId,
  int? distributorId,
}) async {
  final sumber = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(jenis == 'nota_penjualan' ? 'Scan nota penjualan' : 'Scan surat jalan',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Foto lurus dari atas, terang, seluruh lembar masuk bingkai.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Ambil foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Pilih dari galeri'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    ),
  );
  if (sumber == null || !context.mounted) return null;

  final XFile? foto;
  try {
    foto = await ImagePicker().pickImage(source: sumber, maxWidth: 1600, imageQuality: 80);
  } on PlatformException {
    if (context.mounted) {
      tampilPesan(context, 'Kamera belum diizinkan. Buka Scan QR sekali lalu izinkan kamera, atau pilih dari galeri.',
          error: true);
    }
    return null;
  }
  if (foto == null || !context.mounted) return null;

  // Dialog tunggu selama AI membaca (bisa 5-30 detik)
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          SizedBox(width: 18),
          Expanded(child: Text('AI sedang membaca dokumen…\nBiasanya 5–30 detik.')),
        ]),
      ),
    ),
  );

  try {
    final fd = FormData.fromMap({
      'jenis': jenis,
      'perjalanan_id': ?perjalananId,
      'distributor_id': ?distributorId,
      'foto': await MultipartFile.fromFile(foto.path, filename: foto.name),
    });
    final hasil = await Api.instance.upload('/scan', fd) as Map<String, dynamic>;
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    return hasil;
  } on ApiException catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      tampilPesan(context, e.message, error: true);
    }
    return null;
  }
}

/// Simpan pasangan "nama di dokumen -> barang" agar scan berikutnya langsung dikenali.
Future<void> ingatNamaBarang(String namaDokumen, int barangId, {int? distributorId}) async {
  if (namaDokumen.trim().isEmpty) return;
  try {
    await Api.instance.post('/barang-alias', data: {
      'nama_di_dokumen': namaDokumen,
      'barang_id': barangId,
      'distributor_id': ?distributorId,
    });
  } on ApiException {
    // tidak fatal: hanya kamus nama
  }
}

/// Kartu kuning berisi nama barang dari dokumen yang belum dikenali sistem.
class KartuBelumDikenali extends StatelessWidget {
  const KartuBelumDikenali({super.key, required this.items, required this.onPilih, this.onHapus});
  final List<Map<String, dynamic>> items;
  final void Function(Map<String, dynamic> item) onPilih;
  final void Function(Map<String, dynamic> item)? onHapus;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        decoration: BoxDecoration(color: AppColors.menipisBg, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Belum dikenali — pilih barang yang sesuai',
              style: TextStyle(color: AppColors.menipis, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final i in items)
            Row(children: [
              Expanded(
                child: Text('"${i['nama_dokumen']}" · ${i['jumlah'] ?? '?'}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              TextButton(onPressed: () => onPilih(i), child: const Text('Pilih')),
              if (onHapus != null)
                IconButton(
                  onPressed: () => onHapus!(i),
                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                ),
            ]),
        ]),
      );
}

/// Ringkasan hasil Scan AI di atas form: kolom yang diisi AI + peringatan yang perlu dicek.
class KartuHasilAI extends StatelessWidget {
  const KartuHasilAI({super.key, required this.judul, required this.diisi, required this.peringatan, required this.onTutup});
  final String judul;
  final List<String> diisi;
  final List<String> peringatan;
  final VoidCallback onTutup;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.auto_awesome_rounded, color: AppColors.blue, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(judul, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy))),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onTutup,
              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
            ),
          ]),
          if (diisi.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 10, top: 2),
              child: Text('Diisi AI: ${diisi.join(', ')}. Periksa sebelum menyimpan.',
                  style: const TextStyle(fontSize: 13, color: AppColors.navy)),
            ),
          for (final w in peringatan)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.menipis),
                const SizedBox(width: 6),
                Expanded(child: Text(w, style: const TextStyle(fontSize: 13, color: AppColors.menipis))),
              ]),
            ),
        ]),
      );
}
