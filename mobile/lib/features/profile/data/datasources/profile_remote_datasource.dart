import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/constants/api_config.dart';
import '../../../../core/error/error.dart';
import '../../../../data/database/database_helper.dart';
import '../../domain/entities/deletion_request.dart';
import '../../domain/repositories/profile_repository.dart';

class ProfileRemoteDataSource implements ProfileRepository {
  const ProfileRemoteDataSource({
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

  @override
  Future<DeletionRequestResult> getDeletionStatus() async => _parseDeletion(
    await _send(
      'GET',
      '/me/deletion-requests',
      fallbackMessage: 'Gagal memuat status penghapusan akun.',
    ),
  );

  @override
  Future<DeletionRequestResult> submitDeletionRequest({
    required String recoveryCode,
  }) async {
    final result = _parseDeletion(
      await _send(
        'POST',
        '/me/deletion-requests',
        body: {'code': recoveryCode.trim()},
        fallbackMessage:
            'Gagal mengirim permintaan penghapusan akun. Silakan coba lagi.',
      ),
    );
    if (!result.isScheduled) throw _invalidResponse;
    return result;
  }

  @override
  Future<void> cancelDeletionRequest() async {
    await _send(
      'DELETE',
      '/me/deletion-requests',
      fallbackMessage: 'Gagal membatalkan penghapusan akun. Silakan coba lagi.',
    );
  }

  static const _invalidResponse = AppFailure(
    code: AppErrorCode.invalidResponse,
    title: 'Format Data Tidak Sesuai',
    message: 'Format respons penghapusan akun tidak valid.',
  );

  static DeletionRequestResult _parseDeletion(Object? payload) {
    final data = payload is Map ? payload['data'] : null;
    if (data is! Map) throw _invalidResponse;
    if (data['status'] != 'scheduled') return const DeletionRequestResult();

    final date = DateTime.tryParse(data['executeAfter']?.toString() ?? '');
    if (date == null) throw _invalidResponse;
    return DeletionRequestResult(executeAfter: date);
  }

  @override
  Future<void> logout() async {
    await _send(
      'POST',
      '/auth/logout',
      fallbackMessage: 'Gagal keluar dari akun. Silakan coba lagi.',
    );
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    required String fallbackMessage,
  }) async {
    final token = await accessToken();
    if (token == null || token.trim().isEmpty) {
      throw const AppFailure.unauthorized();
    }

    final uri = Uri.tryParse('$baseUrl$path');
    final validScheme = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    if (!validScheme) {
      throw const AppFailure(
        code: AppErrorCode.unknown,
        title: 'Terjadi Kesalahan',
        message: 'Koneksi server belum tersedia.',
      );
    }

    final transport = client ?? http.Client();
    try {
      final request = http.Request(method, uri)
        ..headers.addAll({
          'Authorization': 'Bearer ${token.trim()}',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        });
      if (body != null) request.body = jsonEncode(body);
      final response = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));

      final decoded = _decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return decoded;
      }
      throw ErrorMapper.fromHttpResponse(
        response.statusCode,
        decoded,
        fallbackMessage: fallbackMessage,
      );
    } on SocketException {
      throw const AppFailure.offline();
    } on TimeoutException {
      throw const AppFailure.timeout();
    } on http.ClientException {
      throw const AppFailure.offline(
        message:
            'Koneksi ke server terputus. Periksa jaringan Anda lalu coba lagi.',
      );
    } finally {
      if (client == null) transport.close();
    }
  }

  Object? _decode(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}
