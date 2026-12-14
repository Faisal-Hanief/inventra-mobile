import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme.dart';

/// Kamera untuk membaca QR label barang. Mengembalikan isi QR (kode_barang) lewat Navigator.pop.
class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  final _kamera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _selesai = false;

  @override
  void dispose() {
    _kamera.dispose();
    super.dispose();
  }

  void _terdeteksi(BarcodeCapture hasil) {
    if (_selesai) return;
    final kode = hasil.barcodes.isEmpty ? null : hasil.barcodes.first.rawValue?.trim();
    if (kode == null || kode.isEmpty) return;
    _selesai = true;
    Navigator.of(context).pop(kode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan QR barang'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on_rounded),
            onPressed: () => _kamera.toggleTorch(),
          ),
        ],
      ),
      body: Stack(alignment: Alignment.center, children: [
        MobileScanner(controller: _kamera, onDetect: _terdeteksi),
        // Bingkai bidik
        Container(
          width: 250,
          height: 250,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.sky, width: 4),
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        const Positioned(
          bottom: 60,
          child: Text('Arahkan kamera ke QR pada label barang',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}
