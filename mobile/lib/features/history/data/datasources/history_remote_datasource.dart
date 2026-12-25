import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/error/error.dart';
import '../../domain/entities/activity_score.dart';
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

  @override
  Future<ActivityScore> getMyScore({int? groupId}) async {
    final query = groupId != null ? {'group_id': '$groupId'} : null;
    final payload = await _getJson(['attendances', 'me', 'score'], query: query);
    final rawMap = payload is Map<String, dynamic> && payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : payload is Map<String, dynamic>
        ? payload
        : null;
    if (rawMap == null) {
      throw const AppFailure(
        code: AppErrorCode.invalidResponse,
        title: 'Format Data Tidak Sesuai',
        message: 'Format skor keaktifan tidak valid.',
      );
    }
    int readInt(String key) => switch (rawMap[key]) {
      final num v => v.toInt(),
      final String s => int.tryParse(s) ?? 0,
      _ => 0,
    };
    double? readDouble(String key) => switch (rawMap[key]) {
      final num v => v.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };
    final rawGroupId = rawMap['group_id'];
    return ActivityScore(
      groupId: rawGroupId is num ? rawGroupId.toInt() : groupId,
      eligibleEvents: readInt('eligible_events'),
      countedEvents: readInt('counted_events'),
      hadir: readInt('hadir'),
      izinDisetujui: readInt('izin_disetujui'),
      izinPending: readInt('izin_pending'),
      izinDitolak: readInt('izin_ditolak'),
      ditolak: readInt('ditolak'),
      tidakHadir: readInt('tidak_hadir'),
      scorePercent: readDouble('score_percent'),
    );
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

  @override
  Future<ActivityScore> getMyScore({int? groupId}) async {
    final hadir = dummyHistoryItems
        .where((i) => i.status == AttendanceStatus.hadir)
        .length;
    final izinDisetujui = dummyHistoryItems
        .where((i) => i.status == AttendanceStatus.izinDisetujui)
        .length;
    final izinPending = dummyHistoryItems
        .where((i) => i.status == AttendanceStatus.izinPending)
        .length;
    final izinDitolak = dummyHistoryItems
        .where((i) => i.status == AttendanceStatus.izinDitolak)
        .length;
    final ditolak = dummyHistoryItems
        .where((i) => i.status == AttendanceStatus.ditolak)
        .length;
    final eligible = dummyHistoryItems.length;
    final counted = eligible - izinDisetujui;
    return ActivityScore(
      groupId: groupId,
      eligibleEvents: eligible,
      countedEvents: counted,
      hadir: hadir,
      izinDisetujui: izinDisetujui,
      izinPending: izinPending,
      izinDitolak: izinDitolak,
      ditolak: ditolak,
      tidakHadir: 0,
      scorePercent: counted > 0
          ? double.parse(((hadir / counted) * 100).toStringAsFixed(1))
          : null,
    );
  }
}
