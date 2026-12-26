import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../data/database/database_helper.dart';
import '../constants/api_config.dart';
import '../error/error.dart';

/// Pengirim permintaan bersesi ke backend. Semua kegagalan menjadi
/// [AppFailure].
class ApiClient {
  const ApiClient({
    this.baseUrl = apiBaseUrl,
    this.accessToken = _sessionToken,
    this.onSessionRejected = _clearSession,
    this.client,
  });

  final String baseUrl;
  final Future<String?> Function() accessToken;

  /// Dipanggil dengan token yang ditolak server (dicabut, kedaluwarsa, atau
  /// akun nonaktif). Bawaannya menghapus sesi lokal beserta pengingat.
  final Future<void> Function(String token) onSessionRejected;
  final http.Client? client;

  static Future<String?> _sessionToken() async {
    final session = await DatabaseHelper.instance.getSession();
    return session?['token']?.toString();
  }

  static Future<void> _clearSession(String token) =>
      DatabaseHelper.instance.clearRejectedSession(token);

  static bool _isSessionRejected(http.Response response) {
    if (response.statusCode != 401 && response.statusCode != 403) return false;
    try {
      final code = (jsonDecode(response.body) as Map)['code'];
      return code == 'SESSION_INVALID' || code == 'ACCOUNT_INACTIVE';
    } catch (_) {
      return false;
    }
  }

  /// Respons mentah, untuk file seperti CSV dan foto.
  Future<http.Response> send(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    if (body != null) {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
    }
    return _send(request, const Duration(seconds: 15));
  }

  /// Mengunggah satu file. [requestId] mencegah data ganda saat dikirim ulang.
  Future<void> upload(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required File file,
    required String requestId,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
      ..headers['Idempotency-Key'] = requestId
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile.fromBytes(
          fileField,
          await file.readAsBytes(),
          filename: 'bukti',
        ),
      );
    await _send(request, const Duration(seconds: 30));
  }

  Future<http.Response> _send(
    http.BaseRequest request,
    Duration timeout,
  ) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) throw const AppFailure.unauthorized();
    request.headers['Authorization'] = 'Bearer $token';

    final transport = client ?? http.Client();
    try {
      final response = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode != 200 && response.statusCode != 201) {
        if (_isSessionRejected(response)) {
          try {
            await onSessionRejected(token);
          } catch (_) {
            // Pemanggil tetap menerima error sesi; dibersihkan saat login ulang.
          }
        }
        throw ErrorMapper.fromHttpResponse(response.statusCode, response.body);
      }
      return response;
    } catch (error) {
      throw ErrorMapper.fromException(error);
    } finally {
      if (client == null) transport.close();
    }
  }

  /// Membaca isi `data` dari respons JSON dengan [parse].
  Future<T> sendJson<T>(
    String method,
    String path,
    T Function(dynamic data) parse, {
    Map<String, Object?>? body,
  }) async {
    final response = await send(method, path, body: body);
    try {
      return parse((jsonDecode(response.body) as Map)['data']);
    } on FormatException catch (error) {
      throw ErrorMapper.fromException(error);
    } on Error {
      // TypeError dan ArgumentError berarti respons tidak sesuai kontrak.
      throw ErrorMapper.fromException(
        const FormatException('Bentuk respons tidak sesuai kontrak.'),
      );
    }
  }
}
