import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'app_error_code.dart';
import 'app_exception.dart';
import 'app_failure.dart';

/// Pemeta tunggal dari respons HTTP dan exception Dart ke [AppFailure] /
/// [AppException].
///
/// Menjamin seluruh kode error PRD (`OUT_OF_RANGE`, `WINDOW_CLOSED`,
/// `MOCKED_LOCATION`, `ALREADY_ATTENDED`, HTTP `401`/`403`/`404`/`422`/`5xx`,
/// offline, dan timeout) menghasilkan pesan Bahasa Indonesia yang jelas dan
/// menyebutkan tindakan lanjutan bagi pengguna.
class ErrorMapper {
  ErrorMapper._();

  /// Memetakan respons HTTP non-2xx menjadi [AppFailure].
  ///
  /// Parameter [body] dapat berupa `Map<String, dynamic>`, `String` JSON,
  /// atau `null`.
  static AppFailure fromHttpResponse(
    int statusCode,
    Object? body, {
    String? fallbackMessage,
  }) {
    final map = _asMap(body);
    final rawCode = _readString(map, const ['code', 'error_code', 'errorCode']);
    final parsedCode = AppErrorCode.tryParse(rawCode);
    final serverMessage = _readString(map, const ['message', 'detail']);
    final fieldErrors = _extractFieldErrors(map);

    if (parsedCode != null) {
      return _buildFailure(
        code: parsedCode,
        statusCode: statusCode,
        serverMessage: serverMessage,
        details: map ?? const {},
        fieldErrors: fieldErrors,
        fallbackMessage: fallbackMessage,
      );
    }

    final statusMappedCode = _codeFromStatus(statusCode, fieldErrors);
    return _buildFailure(
      code: statusMappedCode,
      statusCode: statusCode,
      serverMessage: serverMessage,
      details: map ?? const {},
      fieldErrors: fieldErrors,
      fallbackMessage: fallbackMessage,
    );
  }

  /// Helper untuk layer `data` agar langsung melempar [AppException] dari
  /// respons HTTP non-2xx.
  static AppException exceptionFromHttpResponse(
    int statusCode,
    Object? body, {
    String? fallbackMessage,
  }) {
    final map = _asMap(body);
    final failure = fromHttpResponse(
      statusCode,
      map,
      fallbackMessage: fallbackMessage,
    );
    return AppException(
      code: failure.code,
      message: failure.message,
      statusCode: statusCode,
      fieldErrors: failure.fieldErrors,
      details: map ?? const {},
      retrySameRequest: failure.retrySameRequest,
    );
  }

  /// Memetakan sembarang exception (jaringan, timeout, [AppException], dll.)
  /// menjadi [AppFailure] untuk ditampilkan oleh UI.
  static AppFailure fromException(Object error, {String? fallbackMessage}) {
    if (error is AppFailure) return error;

    if (error is AppException) {
      return _buildFailure(
        code: error.code,
        statusCode: error.statusCode,
        serverMessage: error.message.trim().isNotEmpty ? error.message : null,
        details: error.details,
        fieldErrors: error.fieldErrors,
        retrySameRequestOverride: error.retrySameRequest,
        fallbackMessage: fallbackMessage,
        preferServerMessage: true,
      );
    }

    if (error is SocketException) {
      return const AppFailure(
        code: AppErrorCode.offline,
        title: 'Tidak Ada Koneksi Internet',
        message:
            'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda lalu coba lagi.',
        canRetry: true,
        retrySameRequest: true,
      );
    }

    if (error is TimeoutException) {
      return const AppFailure(
        code: AppErrorCode.timeout,
        title: 'Waktu Koneksi Habis',
        message:
            'Server terlalu lama merespons. Silakan coba lagi untuk memastikan status permintaan Anda.',
        canRetry: true,
        retrySameRequest: true,
      );
    }

    if (error is FormatException) {
      return const AppFailure(
        code: AppErrorCode.invalidResponse,
        title: 'Format Data Tidak Sesuai',
        message:
            'Data dari server tidak dapat dibaca dengan benar. Silakan coba lagi nanti.',
        canRetry: true,
      );
    }

    // Deteksi ClientException (mis. dari package:http) tanpa menambah
    // ketergantungan package:http ke core/error agar layer domain tetap murni.
    if (error.runtimeType.toString().contains('ClientException')) {
      return const AppFailure(
        code: AppErrorCode.offline,
        title: 'Koneksi Terputus',
        message:
            'Koneksi ke server terputus. Periksa jaringan Anda lalu coba lagi.',
        canRetry: true,
        retrySameRequest: true,
      );
    }

    return AppFailure(
      code: AppErrorCode.unknown,
      title: 'Terjadi Kesalahan',
      message:
          fallbackMessage ??
          'Terjadi kesalahan yang tidak terduga. Silakan coba lagi.',
      canRetry: true,
    );
  }

  static AppErrorCode _codeFromStatus(
    int statusCode,
    Map<String, String> fieldErrors,
  ) {
    if (statusCode == 401) return AppErrorCode.unauthorized;
    if (statusCode == 403) return AppErrorCode.forbidden;
    if (statusCode == 404) return AppErrorCode.notFound;
    if (statusCode == 408 || statusCode == 504) return AppErrorCode.timeout;
    if (statusCode == 422 || (statusCode == 400 && fieldErrors.isNotEmpty)) {
      return AppErrorCode.validation;
    }
    if (statusCode == 400) return AppErrorCode.validation;
    if (statusCode >= 500) return AppErrorCode.serverError;
    return AppErrorCode.unknown;
  }

  static AppFailure _buildFailure({
    required AppErrorCode code,
    int? statusCode,
    String? serverMessage,
    Map<String, Object?> details = const {},
    Map<String, String> fieldErrors = const {},
    bool? retrySameRequestOverride,
    String? fallbackMessage,
    bool preferServerMessage = false,
  }) {
    String pickMessage(String defaultMessage) {
      if (preferServerMessage &&
          serverMessage != null &&
          serverMessage.isNotEmpty) {
        return serverMessage;
      }
      return defaultMessage;
    }

    switch (code) {
      case AppErrorCode.outOfRange:
        return AppFailure(
          code: code,
          title: 'Di Luar Radius Presensi',
          message: pickMessage(_formatOutOfRangeMessage(details)),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.windowClosed:
        return AppFailure(
          code: code,
          title: 'Jendela Presensi Tutup',
          message: pickMessage(
            'Jadwal presensi belum dibuka atau sudah ditutup. Periksa waktu presensi kegiatan ini.',
          ),
          statusCode: statusCode,
          canRetry: false,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.mockedLocation:
        return AppFailure(
          code: code,
          title: 'Lokasi Palsu Terdeteksi',
          message: pickMessage(
            'Presensi ditolak karena lokasi palsu terdeteksi. Nonaktifkan aplikasi Fake GPS lalu coba lagi.',
          ),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.alreadyAttended:
        return AppFailure(
          code: code,
          title: 'Presensi Sudah Tercatat',
          message: pickMessage(
            'Kehadiran Anda untuk kegiatan ini sudah tercatat. Buka menu Riwayat untuk melihat bukti presensi.',
          ),
          statusCode: statusCode,
          canRetry: false,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.inaccurateLocation:
        return AppFailure(
          code: code,
          title: 'Akurasi GPS Rendah',
          message: pickMessage(
            'Lokasi belum cukup akurat. Pindah ke area yang lebih terbuka lalu muat ulang lokasi.',
          ),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.invalidPhoto:
        return AppFailure(
          code: code,
          title: 'Foto Tidak Valid',
          message: pickMessage(
            'Foto bukti tidak dapat diterima. Silakan ambil foto ulang dengan pencahayaan yang jelas.',
          ),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.unauthorized:
        return AppFailure(
          code: code,
          title: 'Sesi Berakhir',
          message: pickMessage(
            'Sesi Anda telah berakhir. Silakan masuk kembali untuk melanjutkan.',
          ),
          statusCode: statusCode ?? 401,
          canRetry: false,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.forbidden:
        return AppFailure(
          code: code,
          title: 'Akses Ditolak',
          message:
              (serverMessage != null && serverMessage.isNotEmpty)
                  ? serverMessage
                  : 'Anda tidak memiliki hak akses untuk membuka halaman atau data ini.',
          statusCode: statusCode ?? 403,
          canRetry: false,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.notFound:
        return AppFailure(
          code: code,
          title: 'Data Tidak Ditemukan',
          message:
              (serverMessage != null && serverMessage.isNotEmpty)
                  ? serverMessage
                  : 'Data yang Anda cari sudah tidak tersedia atau telah dihapus.',
          statusCode: statusCode ?? 404,
          canRetry: false,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.validation:
        return AppFailure(
          code: code,
          title: 'Periksa Kembali Data',
          message:
              (serverMessage != null && serverMessage.isNotEmpty)
                  ? serverMessage
                  : 'Beberapa isian belum valid. Periksa kembali kolom yang ditandai lalu kirim ulang.',
          statusCode: statusCode ?? 422,
          fieldErrors: fieldErrors,
          canRetry: false,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.offline:
        return AppFailure(
          code: code,
          title: 'Tidak Ada Koneksi Internet',
          message: pickMessage(
            'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda lalu coba lagi.',
          ),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? true,
        );

      case AppErrorCode.timeout:
        return AppFailure(
          code: code,
          title: 'Waktu Koneksi Habis',
          message: pickMessage(
            'Server terlalu lama merespons. Silakan coba lagi untuk memeriksa status permintaan Anda.',
          ),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? true,
        );

      case AppErrorCode.serverError:
        return AppFailure(
          code: code,
          title: 'Gangguan Server',
          message: pickMessage(
            'Server sedang mengalami gangguan. Silakan coba lagi beberapa saat lagi.',
          ),
          statusCode: statusCode ?? 500,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? true,
        );

      case AppErrorCode.invalidResponse:
        return AppFailure(
          code: code,
          title: 'Format Data Tidak Sesuai',
          message: pickMessage(
            'Data dari server tidak dapat dibaca dengan benar. Silakan coba lagi nanti.',
          ),
          statusCode: statusCode,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? false,
        );

      case AppErrorCode.unknown:
        return AppFailure(
          code: code,
          title: 'Terjadi Kesalahan',
          message:
              (serverMessage != null && serverMessage.isNotEmpty)
                  ? serverMessage
                  : (fallbackMessage ??
                      'Terjadi kesalahan saat memproses permintaan. Silakan coba lagi.'),
          statusCode: statusCode,
          fieldErrors: fieldErrors,
          canRetry: true,
          retrySameRequest: retrySameRequestOverride ?? false,
        );
    }
  }

  static String _formatOutOfRangeMessage(Map<String, Object?> details) {
    final distance = _readNum(details, const ['distance_m', 'distanceMeters']);
    final radius = _readNum(details, const ['radius_m', 'radiusMeters']);
    if (distance != null && radius != null) {
      return 'Jarak Anda ${distance.toStringAsFixed(1)} m dari titik kegiatan '
          '(batas radius ${radius.toStringAsFixed(0)} m). Mendekatlah ke lokasi lalu coba lagi.';
    }
    if (distance != null) {
      return 'Jarak Anda ${distance.toStringAsFixed(1)} m di luar radius kegiatan. '
          'Mendekatlah ke lokasi lalu coba lagi.';
    }
    return 'Lokasi Anda berada di luar radius kegiatan. Mendekatlah ke area kegiatan lalu coba lagi.';
  }

  static Map<String, Object?>? _asMap(Object? body) {
    if (body is Map<String, Object?>) return body;
    if (body is Map) {
      return body.map((key, value) => MapEntry(key.toString(), value));
    }
    if (body is String && body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map) {
          return decoded.map((key, value) => MapEntry(key.toString(), value));
        }
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  static String? _readString(Map<String, Object?>? map, List<String> keys) {
    if (map == null) return null;
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  static num? _readNum(Map<String, Object?>? map, List<String> keys) {
    if (map == null) return null;
    for (final key in keys) {
      final value = map[key];
      if (value is num) return value;
      if (value is String) {
        final parsed = num.tryParse(value.trim());
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  static Map<String, String> _extractFieldErrors(Map<String, Object?>? map) {
    if (map == null) return const {};
    final raw = map['errors'] ?? map['fields'] ?? map['field_errors'];
    final result = <String, String>{};

    if (raw is Map) {
      for (final entry in raw.entries) {
        final key = entry.key.toString().trim();
        if (key.isEmpty) continue;
        final value = entry.value;
        if (value is String && value.trim().isNotEmpty) {
          result[key] = value.trim();
        } else if (value is List && value.isNotEmpty) {
          final first = value.first?.toString().trim();
          if (first != null && first.isNotEmpty) {
            result[key] = first;
          }
        }
      }
    } else if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final field = item['field']?.toString().trim();
          final msg = item['message']?.toString().trim();
          if (field != null &&
              field.isNotEmpty &&
              msg != null &&
              msg.isNotEmpty) {
            result[field] = msg;
          }
        }
      }
    }

    return result.isEmpty ? const {} : Map.unmodifiable(result);
  }
}
