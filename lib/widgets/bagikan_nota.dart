import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api.dart';
import 'common.dart';

/// Unduh PDF nota dari server lalu buka menu bagikan Android (WhatsApp, dll.).
Future<void> bagikanNota(BuildContext context, {required int id, required String noNota, String? toko}) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          SizedBox(width: 16),
          Expanded(child: Text('Menyiapkan nota PDF…')),
        ]),
      ),
    ),
  );

  try {
    final bytes = await Api.instance.unduh('/penjualan/$id/nota');
    final folder = await getTemporaryDirectory();
    final file = File('${folder.path}/Nota $noNota.pdf');
    await file.writeAsBytes(bytes, flush: true);

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // tutup dialog

    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      text: toko == null ? 'Nota $noNota' : 'Nota $noNota untuk $toko',
    ));
  } on ApiException catch (e) {
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    tampilPesan(context, e.message, error: true);
  } catch (_) {
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    tampilPesan(context, 'Nota gagal dibagikan.', error: true);
  }
}
