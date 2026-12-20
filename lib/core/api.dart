import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Alamat default untuk emulator Android (10.0.2.2 = localhost laptop).
/// Untuk HP asli, ubah lewat tombol "Alamat server" di layar login,
/// contoh: http://192.168.1.5:8000/api/v1
const defaultBaseUrl = 'http://10.0.2.2:8000/api/v1';

class ApiException implements Exception {
  ApiException(this.message, {this.status, this.errors});
  final String message;
  final int? status;
  final Map<String, dynamic>? errors;

  @override
  String toString() => message;
}

class Api {
  Api._();
  static final Api instance = Api._();

  final storage = const FlutterSecureStorage();
  late final Dio _dio = Dio(BaseOptions(
    baseUrl: defaultBaseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
    headers: {'Accept': 'application/json'},
  ))
    ..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await storage.read(key: 'token');
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));

  /// Dipanggil sekali saat aplikasi dibuka.
  Future<void> init() async {
    _dio.options.baseUrl = await storage.read(key: 'base_url') ?? defaultBaseUrl;
  }

  String get baseUrl => _dio.options.baseUrl;

  Future<void> setBaseUrl(String url) async {
    final bersih = url.trim().replaceAll(RegExp(r'/+$'), '');
    _dio.options.baseUrl = bersih;
    await storage.write(key: 'base_url', value: bersih);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _kirim(() => _dio.get(path, queryParameters: query));

  Future<dynamic> post(String path, {Object? data}) => _kirim(() => _dio.post(path, data: data));

  Future<dynamic> put(String path, {Object? data}) => _kirim(() => _dio.put(path, data: data));

  Future<dynamic> patch(String path, {Object? data}) => _kirim(() => _dio.patch(path, data: data));

  Future<dynamic> delete(String path) => _kirim(() => _dio.delete(path));

  /// Unggah file (multipart) dengan batas waktu lebih panjang, mis. untuk Scan AI.
  Future<dynamic> upload(String path, FormData data, {Duration batas = const Duration(seconds: 120)}) =>
      _kirim(() => _dio.post(path, data: data, options: Options(sendTimeout: batas, receiveTimeout: batas)));

  /// Unduh file (mis. PDF nota) sebagai bytes.
  Future<List<int>> unduh(String path) async {
    try {
      final res = await _dio.get<List<int>>(path,
          options: Options(responseType: ResponseType.bytes, headers: {'Accept': 'application/pdf'}));
      return res.data ?? [];
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) throw ApiException('Fitur ini hanya untuk pemilik.', status: 403);
      if (e.response?.statusCode == 404) throw ApiException('Nota tidak ditemukan.', status: 404);
      throw ApiException('Nota gagal diunduh. Cek koneksi ke server.', status: e.response?.statusCode);
    }
  }

  /// Mengembalikan isi "data" dari respons { success, message, data }.
  Future<dynamic> _kirim(Future<Response> Function() kirim) async {
    try {
      final res = await kirim();
      return (res.data as Map<String, dynamic>)['data'];
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map<String, dynamic>) {
        throw ApiException(
          body['message']?.toString() ?? 'Terjadi kesalahan.',
          status: e.response?.statusCode,
          errors: body['errors'] is Map<String, dynamic> ? body['errors'] as Map<String, dynamic> : null,
        );
      }
      if (e.type == DioExceptionType.receiveTimeout || e.type == DioExceptionType.sendTimeout) {
        throw ApiException('Server terlalu lama menjawab. Coba lagi.');
      }
      if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.connectionError) {
        throw ApiException('Tidak bisa terhubung ke server. Cek alamat server dan jaringan.');
      }
      throw ApiException('Terjadi kesalahan (${e.response?.statusCode ?? 'jaringan'}).', status: e.response?.statusCode);
    }
  }
}
