import 'package:flutter/foundation.dart';

import '../core/api.dart';

class AppUser {
  AppUser({required this.id, required this.name, required this.username, required this.role});

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        username: j['username'] as String,
        role: j['role'] as String,
      );

  final int id;
  final String name;
  final String username;
  final String role;

  bool get isPemilik => role == 'pemilik';
  String get labelPeran => isPemilik ? 'Pemilik' : 'Petugas Gudang';
}

class AuthProvider extends ChangeNotifier {
  AppUser? user;
  bool memuat = true;

  bool get masuk => user != null;

  /// Cek token tersimpan saat aplikasi dibuka.
  Future<void> mulai() async {
    await Api.instance.init();
    final token = await Api.instance.storage.read(key: 'token');
    if (token != null) {
      try {
        user = AppUser.fromJson(await Api.instance.get('/me') as Map<String, dynamic>);
      } catch (_) {
        await Api.instance.storage.delete(key: 'token');
      }
    }
    memuat = false;
    notifyListeners();
  }

  Future<void> login(String username, String password) async {
    final data = await Api.instance.post('/login', data: {
      'username': username.trim(),
      'password': password,
      'device_name': 'inventra-mobile',
    }) as Map<String, dynamic>;
    await Api.instance.storage.write(key: 'token', value: data['token'] as String);
    user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await Api.instance.post('/logout');
    } catch (_) {
      // Tetap keluar walaupun server tidak bisa dihubungi
    }
    await Api.instance.storage.delete(key: 'token');
    user = null;
    notifyListeners();
  }
}
