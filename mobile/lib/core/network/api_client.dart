import 'dart:convert';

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
    this.client,
  });

  final String baseUrl;
  final Future<String?> Function() accessToken;
  final http.Client? client;

  static Future<String?> _sessionToken() async {
    final session = await DatabaseHelper.instance.getSession();
    return session?['token']?.toString();
  }

  /// Respons mentah, untuk file seperti CSV dan foto.
  Future<http.Response> send(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) throw const AppFailure.unauthorized();

    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
    }

    final transport = client ?? http.Client();
    try {
      final response = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200 && response.statusCode != 201) {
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
