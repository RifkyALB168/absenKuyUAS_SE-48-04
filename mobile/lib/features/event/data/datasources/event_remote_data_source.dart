import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/error/error.dart';
import '../../domain/entities/event.dart';
import '../models/event_model.dart';

/// Kegagalan panggilan ke endpoints events.
///
/// [code] adalah kode dari server (`UNAUTHENTICATED`, `FORBIDDEN`,
/// `NOT_FOUND`, `INVALID_REQUEST`, `INVALID_SCHEDULE`, `RADIUS_TOO_SMALL`,
/// `INVALID_LOCATION`); null berarti kegagalan bukan dari server,
/// misalnya koneksi terputus atau bentuk respons tidak sesuai kontrak.
class EventRemoteFailure implements Exception {
  const EventRemoteFailure({
    required this.message,
    this.statusCode,
    this.code,
  });

  final String message;
  final int? statusCode;
  final String? code;

  AppFailure toAppFailure() {
    final status = statusCode;
    if (status == null) {
      return ErrorMapper.fromException(this, fallbackMessage: message);
    }
    return ErrorMapper.fromHttpResponse(status, {
      'code': code,
      'message': message,
    });
  }

  @override
  String toString() => message;
}

/// Pemanggil langsung endpoints events backend, satu metode per endpoint.
class EventRemoteDataSource {
  EventRemoteDataSource({
    required this.baseUrl,
    required this.accessToken,
    this.client,
  });

  final Uri baseUrl;
  final Future<String?> Function() accessToken;
  final http.Client? client;

  /// `GET /groups/:id/events` — kegiatan kelompok, kegiatan dibatalkan tidak ada.
  Future<List<EventModel>> getGroupEvents(String groupId) async {
    final body = await _send('GET', ['groups', _id(groupId, 'ID kelompok'), 'events']);
    final raw = body['data'];
    if (raw is! List) {
      throw const EventRemoteFailure(
        message: 'Format daftar kegiatan tidak valid.',
      );
    }
    return raw
        .whereType<Map<String, dynamic>>()
        .map(EventModel.fromJson)
        .toList();
  }

  /// `GET /events/:id`
  Future<EventModel> getEventById(String id) async {
    final body = await _send('GET', ['events', _id(id, 'ID kegiatan')]);
    return EventModel.fromJson(_dataObject(body));
  }

  /// `POST /groups/:id/events`
  Future<EventModel> createEvent(Event event) async {
    final body = await _send(
      'POST',
      ['groups', _id(event.groupId, 'ID kelompok'), 'events'],
      payload: _payload(event),
    );
    return EventModel.fromJson(_dataObject(body));
  }

  /// `PATCH /events/:id` — tulis-terakhir menang, tidak ada field versi.
  Future<EventModel> updateEvent(Event event) async {
    final body = await _send(
      'PATCH',
      ['events', _id(event.id, 'ID kegiatan')],
      payload: _payload(event),
    );
    return EventModel.fromJson(_dataObject(body));
  }

  /// Isi POST/PATCH: hanya kunci yang boleh diubah klien kegiatan.
  Map<String, dynamic> _payload(Event event) {
    return {
      'title': event.title,
      'description': event.description,
      'schedule': event.schedule.toUtc().toIso8601String(),
      if (event.endsAt != null) 'ends_at': event.endsAt!.toUtc().toIso8601String(),
      'window_open': event.windowOpen.toUtc().toIso8601String(),
      'window_close': event.windowClose.toUtc().toIso8601String(),
      'lat': event.latitude,
      'lng': event.longitude,
      'address': event.address,
      'radius_m': event.radiusMeters,
      if (event.status != EventStatus.unknown) 'status': event.status.name,
    };
  }

  String _id(String value, String label) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw EventRemoteFailure(
        statusCode: 400,
        code: 'INVALID_REQUEST',
        message: '$label tidak valid.',
      );
    }
    return trimmed;
  }

  Map<String, dynamic> _dataObject(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is! Map) {
      throw const EventRemoteFailure(message: 'Format kegiatan tidak valid.');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    List<String> segments, {
    Map<String, dynamic>? payload,
  }) async {
    final token = await accessToken();
    if (token == null || token.trim().isEmpty) {
      throw const EventRemoteFailure(
        statusCode: 401,
        code: 'UNAUTHENTICATED',
        message: 'Sesi berakhir. Silakan masuk kembali.',
      );
    }
    final validScheme = baseUrl.scheme == 'https' || baseUrl.scheme == 'http';
    if (!validScheme || baseUrl.host.isEmpty) {
      throw const EventRemoteFailure(message: 'Koneksi kegiatan belum tersedia.');
    }

    final uri = Uri(
      scheme: baseUrl.scheme,
      host: baseUrl.host,
      port: baseUrl.hasPort ? baseUrl.port : null,
      pathSegments: [
        ...baseUrl.pathSegments.where((segment) => segment.isNotEmpty),
        ...segments,
      ],
    );
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer ${token.trim()}',
        'Accept': 'application/json',
        if (payload != null) 'Content-Type': 'application/json',
      })
      ..body = payload == null ? '' : jsonEncode(payload);

    final transport = client ?? http.Client();
    try {
      final response = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      final decoded = _decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return decoded;
      }
      throw _failure(response.statusCode, decoded);
    } on TimeoutException {
      throw const EventRemoteFailure(
        message: 'Server tidak merespons. Silakan coba lagi.',
      );
    } on http.ClientException {
      throw const EventRemoteFailure(
        message: 'Koneksi ke server terputus. Silakan coba lagi.',
      );
    } finally {
      if (client == null) transport.close();
    }
  }

  Map<String, dynamic> _decode(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : {};
    } on FormatException {
      return {};
    }
  }

  /// Kode errors yang dijanjikan kontrak events backend.
  static const Set<String> _knownCodes = {
    'UNAUTHENTICATED',
    'FORBIDDEN',
    'NOT_FOUND',
    'INVALID_REQUEST',
    'INVALID_SCHEDULE',
    'RADIUS_TOO_SMALL',
    'INVALID_LOCATION',
  };

  EventRemoteFailure _failure(int statusCode, Map<String, dynamic> body) {
    final serverCode = body['code']?.toString();
    final code = _knownCodes.contains(serverCode)
        ? serverCode
        : switch (statusCode) {
            401 => 'UNAUTHENTICATED',
            403 => 'FORBIDDEN',
            404 => 'NOT_FOUND',
            400 => 'INVALID_REQUEST',
            _ => null,
          };
    final message = switch (code) {
      'UNAUTHENTICATED' => 'Sesi berakhir. Silakan masuk kembali.',
      'FORBIDDEN' => 'Akun ini tidak memiliki akses kegiatan tersebut.',
      'NOT_FOUND' => 'Kegiatan sudah tidak tersedia.',
      'INVALID_REQUEST' => 'Isian kegiatan belum sesuai. Periksa kembali.',
      'INVALID_SCHEDULE' =>
        'Jadwal dan jendela presensi tidak urut. Coba ubah waktunya.',
      'RADIUS_TOO_SMALL' => 'Radius kegiatan minimal 30 meter.',
      'INVALID_LOCATION' => 'Titik kegiatan tidak valid. Pilih lokasi kembali.',
      _ when statusCode == 401 => 'Sesi berakhir. Silakan masuk kembali.',
      _ when statusCode == 403 =>
        'Akun ini tidak memiliki akses kegiatan tersebut.',
      _ when statusCode == 404 => 'Kegiatan sudah tidak tersedia.',
      _ when statusCode == 400 => 'Isian kegiatan belum sesuai. Periksa kembali.',
      _ when statusCode >= 500 => 'Server sedang bermasalah. Coba lagi nanti.',
      _ => 'Gagal memuat data kegiatan. Silakan coba lagi.',
    };
    return EventRemoteFailure(
      message: message,
      statusCode: statusCode,
      code: code,
    );
  }
}
