import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../state/auth_provider.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _memuat = false;
  bool _sembunyi = true;
  String? _error;

  Future<void> _masuk() async {
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Isi nama pengguna dan kata sandi.');
      return;
    }
    setState(() {
      _memuat = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().login(_username.text, _password.text);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _aturServer() async {
    final ctrl = TextEditingController(text: Api.instance.baseUrl);
    final hasil = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Alamat server'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: ctrl, keyboardType: TextInputType.url),
          const SizedBox(height: 8),
          const Text('Emulator: http://10.0.2.2:8000/api/v1\nHP: http://IP-laptop:8000/api/v1',
              style: TextStyle(fontSize: 12, color: AppColors.muted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Simpan')),
        ],
      ),
    );
    if (hasil != null && hasil.trim().isNotEmpty) {
      await Api.instance.setBaseUrl(hasil);
      if (mounted) tampilPesan(context, 'Alamat server disimpan');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.gradient),
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Expanded(
              child: Center(
                // Mengecil otomatis saat keyboard muncul agar tidak overflow di layar pendek.
                child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: const [BoxShadow(color: Color(0x4D0F172A), blurRadius: 40, offset: Offset(0, 16))],
                    ),
                    alignment: Alignment.center,
                    child: const InventraLogo(size: 56),
                  ),
                  const SizedBox(height: 18),
                  const Text('INVENTRA',
                      style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 5)),
                  const SizedBox(height: 6),
                  const Text('Stok gudang dan canvas Mega Buwana', style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 15)),
                ]),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(24, 30, 24, 24 + MediaQuery.of(context).padding.bottom),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Selamat datang', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Masuk dengan akun yang diberikan pemilik.', style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 20),
                TextField(
                  controller: _username,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Nama pengguna', prefixIcon: Icon(Icons.person_outline)),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  obscureText: _sembunyi,
                  onSubmitted: (_) => _masuk(),
                  decoration: InputDecoration(
                    labelText: 'Kata sandi',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _sembunyi ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                      icon: Icon(_sembunyi ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _sembunyi = !_sembunyi),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: AppColors.habis, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 20),
                TombolGradient(label: 'Masuk', icon: Icons.arrow_forward_rounded, memuat: _memuat, onPressed: _masuk),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _aturServer,
                  icon: const Icon(Icons.settings_ethernet, size: 18),
                  label: const Text('Alamat server'),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
