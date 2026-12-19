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
  Future<DeletionRequestResult> submitDeletionRequest({String? reason}) async {
    final trimmed = reason?.trim();
    final payload = await _post(
      '/me/deletion-requests',
      body: {if (trimmed != null && trimmed.isNotEmpty) 'reason': trimmed},
      fallbackMessage:
          'Gagal mengirim permintaan penghapusan akun. Silakan coba lagi.',
    );

    final raw = payload is Map<String, dynamic> && payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : payload is Map<String, dynamic>
        ? payload
        : null;
    if (raw == null) {
      throw const AppFailure(
        code: AppErrorCode.invalidResponse,
        title: 'Format Data Tidak Sesuai',
        message: 'Format respons permintaan penghapusan akun tidak valid.',
      );
    }

    final rawDate = (raw['requested_at'] ?? raw['created_at'])?.toString();
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;

    return DeletionRequestResult(
      id: (raw['id'] ?? '').toString(),
      status: (raw['status'] ?? 'pending').toString(),
      requestedAt: (parsedDate ?? DateTime.now()).toUtc(),
      reason: raw['reason']?.toString() ?? trimmed,
    );
  }

  @override
  Future<void> logout() async {
    await _post(
      '/auth/logout',
      fallbackMessage: 'Gagal keluar dari akun. Silakan coba lagi.',
    );
  }

  Future<Object?> _post(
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
      final response = await transport
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer ${token.trim()}',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: body == null ? null : jsonEncode(body),
          )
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
