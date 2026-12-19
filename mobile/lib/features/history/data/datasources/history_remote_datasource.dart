import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/error/error.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../models/attendance_history_model.dart';

class HistoryRemoteDataSource implements HistoryRepository {
  HistoryRemoteDataSource({
    required this.baseUrl,
    required this.accessToken,
    this.client,
  });

  final Uri baseUrl;
  final Future<String?> Function() accessToken;
  final http.Client? client;

  @override
  Future<List<AttendanceHistoryItem>> getMyHistory({
    HistoryFilter? filter,
  }) async {
    final query = (filter != null && filter != HistoryFilter.semua)
        ? {'status': filter.name}
        : null;
    final payload = await _getJson(['attendances', 'me'], query: query);
    final rawList = payload is List
        ? payload
        : payload is Map<String, dynamic> && payload['data'] is List
        ? payload['data'] as List
        : null;
    if (rawList == null) {
      throw const AppFailure(
        code: AppErrorCode.invalidResponse,
        title: 'Format Data Tidak Sesuai',
        message: 'Format data riwayat tidak valid.',
      );
    }
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(AttendanceHistoryModel.fromJson)
        .toList();
  }

  @override
  Future<AttendanceHistoryItem> getHistoryDetail(String id) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const AppFailure(
        code: AppErrorCode.validation,
        title: 'Periksa Kembali Data',
        message: 'ID riwayat tidak valid.',
        statusCode: 400,
        canRetry: false,
      );
    }
    final payload = await _getJson(['attendances', trimmed]);
    final rawMap = payload is Map<String, dynamic> && payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : payload is Map<String, dynamic>
        ? payload
        : null;
    if (rawMap == null) {
      throw const AppFailure(
        code: AppErrorCode.invalidResponse,
        title: 'Format Data Tidak Sesuai',
        message: 'Format detail riwayat tidak valid.',
      );
    }
    return AttendanceHistoryModel.fromJson(rawMap);
  }

  Future<Object?> _getJson(
    List<String> segments, {
    Map<String, String>? query,
  }) async {
    final token = await accessToken();
    if (token == null || token.trim().isEmpty) {
      throw const AppFailure.unauthorized();
    }
    final validScheme = baseUrl.scheme == 'https' || baseUrl.scheme == 'http';
    if (!validScheme || baseUrl.host.isEmpty) {
      throw const AppFailure(
        code: AppErrorCode.unknown,
        title: 'Terjadi Kesalahan',
        message: 'Koneksi riwayat belum tersedia.',
      );
    }

    final uri = Uri(
      scheme: baseUrl.scheme,
      host: baseUrl.host,
      port: baseUrl.hasPort ? baseUrl.port : null,
      pathSegments: [
        ...baseUrl.pathSegments.where((segment) => segment.isNotEmpty),
        ...segments,
      ],
      queryParameters: query,
    );

    final transport = client ?? http.Client();
    try {
      final response = await transport
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer ${token.trim()}',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));

      final decoded = _decode(response.body);
      if (response.statusCode == 200) return decoded;
      throw ErrorMapper.fromHttpResponse(
        response.statusCode,
        decoded,
        fallbackMessage: 'Gagal memuat riwayat kehadiran. Silakan coba lagi.',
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

/// Fallback dummy sebelum backend Affan online agar UI tetap bisa didemokan.
class DummyHistoryRepository implements HistoryRepository {
  const DummyHistoryRepository();

  @override
  Future<List<AttendanceHistoryItem>> getMyHistory({
    HistoryFilter? filter,
  }) async {
    if (filter == null) return dummyHistoryItems;
    return dummyHistoryItems
        .where((item) => filter.matches(item.status))
        .toList();
  }

  @override
  Future<AttendanceHistoryItem> getHistoryDetail(String id) async {
    return dummyHistoryItems.firstWhere(
      (item) => item.id == id,
      orElse: () => throw const AppFailure.notFound(
        message: 'Data riwayat kehadiran tidak ditemukan.',
      ),
    );
  }
}
