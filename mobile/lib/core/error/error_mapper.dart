import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'app_error_code.dart';
import 'app_failure.dart';

/// Pemeta tunggal dari respons HTTP dan exception Dart ke [AppFailure].
class ErrorMapper {
  ErrorMapper._();

  /// Memetakan respons HTTP non-2xx menjadi [AppFailure].
  static AppFailure fromHttpResponse(
    int statusCode,
    Object? body, {
    String? fallbackMessage,
  }) {
    final map = _asMap(body);
    final rawCode = _readString(map, const ['code', 'error_code', 'errorCode']);
    final code = AppErrorCode.tryParse(rawCode) ?? _codeFromStatus(statusCode);
    return _buildFailure(
      code: code,
      statusCode: statusCode,
      serverMessage: _readString(map, const ['message', 'detail']),
      details: map ?? const {},
      fieldErrors: _extractFieldErrors(map),
      fallbackMessage: fallbackMessage,
    );
  }

  /// Memetakan sembarang exception (jaringan, timeout, [AppFailure], dll.)
  /// menjadi [AppFailure] untuk ditampilkan oleh UI.
  static AppFailure fromException(Object error, {String? fallbackMessage}) {
    if (error is AppFailure) return error;
    if (error is SocketException) return const AppFailure.offline();
    if (error is TimeoutException) return const AppFailure.timeout();
    if (error is FormatException) {
      return _buildFailure(code: AppErrorCode.invalidResponse);
    }
    // Deteksi ClientException (package:http) tanpa import http agar domain murni.
    if (error.runtimeType.toString().contains('ClientException')) {
      return const AppFailure.offline(
        message:
            'Koneksi ke server terputus. Periksa jaringan Anda lalu coba lagi.',
      );
    }
    return _buildFailure(
      code: AppErrorCode.unknown,
      fallbackMessage: fallbackMessage,
    );
  }

  static AppErrorCode _codeFromStatus(int statusCode) {
    if (statusCode == 401) return AppErrorCode.unauthorized;
    if (statusCode == 403) return AppErrorCode.forbidden;
    if (statusCode == 404) return AppErrorCode.notFound;
    if (statusCode == 408 || statusCode == 504) return AppErrorCode.timeout;
    if (statusCode == 429) return AppErrorCode.tooManyRequests;
    if (statusCode == 400 || statusCode == 422) return AppErrorCode.validation;
    if (statusCode >= 500) return AppErrorCode.serverError;
    return AppErrorCode.unknown;
  }

  static AppFailure _buildFailure({
    required AppErrorCode code,
    int? statusCode,
    String? serverMessage,
    Map<String, Object?> details = const {},
    Map<String, String> fieldErrors = const {},
    String? fallbackMessage,
  }) {
    final (
      title,
      defaultMessage,
      defaultStatus,
      canRetry,
      retrySame,
      allowServerMessage,
    ) = switch (code) {
      AppErrorCode.outOfRange => (
        'Di Luar Radius Presensi',
        _formatOutOfRangeMessage(details),
        null,
        true,
        false,
        false,
      ),
      AppErrorCode.windowClosed => (
        'Jendela Presensi Tutup',
        'Jadwal presensi belum dibuka atau sudah ditutup. Periksa waktu presensi kegiatan ini.',
        null,
        false,
        false,
        false,
      ),
      AppErrorCode.mockedLocation => (
        'Lokasi Palsu Terdeteksi',
        'Presensi ditolak karena lokasi palsu terdeteksi. Nonaktifkan aplikasi Fake GPS lalu coba lagi.',
        null,
        true,
        false,
        false,
      ),
      AppErrorCode.alreadyAttended => (
        'Presensi Sudah Tercatat',
        'Kehadiran Anda untuk kegiatan ini sudah tercatat. Buka menu Riwayat untuk melihat bukti presensi.',
        null,
        false,
        false,
        false,
      ),
      AppErrorCode.usernameTaken => (
        'Username Sudah Dipakai',
        'Username ini sudah digunakan akun lain. Pilih username lain lalu coba lagi.',
        409,
        false,
        false,
        false,
      ),
      AppErrorCode.invalidJoinCode => (
        'Kode UKM Tidak Valid',
        'Kode UKM tidak ditemukan. Pastikan Anda memasukkan Kode UKM permanen dari Pengurus (bukan Kode Pemulihan Akun pribadi).',
        404,
        false,
        false,
        false,
      ),
      AppErrorCode.groupInactive => (
        'UKM Tidak Aktif',
        'UKM ini sedang nonaktif atau ditangguhkan sehingga belum menerima permintaan bergabung.',
        403,
        false,
        false,
        true,
      ),
      AppErrorCode.joinRequestPending => (
        'Permintaan Masih Menunggu',
        'Permintaan bergabung Anda ke UKM ini masih menunggu persetujuan Pengurus. Periksa status permintaan secara berkala.',
        409,
        false,
        false,
        true,
      ),
      AppErrorCode.joinRequestRejected => (
        'Permintaan Bergabung Ditolak',
        'Permintaan bergabung Anda sebelumnya ditolak Pengurus. Anda dapat mengajukan ulang atau menghubungi Pengurus UKM terkait.',
        403,
        false,
        false,
        true,
      ),
      // Pesan generik wajib non-leaking agar tidak membocorkan keberadaan akun.
      AppErrorCode.recoveryFailed => (
        'Pemulihan Kata Sandi Gagal',
        'Username atau Kode Pemulihan Akun pribadi tidak valid atau sudah digunakan. Pastikan Anda memakai Kode Pemulihan pribadi (bukan Kode UKM), atau hubungi dukungan Admin jika keduanya hilang.',
        400,
        false,
        false,
        false,
      ),
      AppErrorCode.tooManyRequests => (
        'Terlalu Banyak Percobaan',
        'Permintaan dibatasi sementara karena terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.',
        429,
        true,
        false,
        false,
      ),
      AppErrorCode.unauthorized => (
        'Sesi Berakhir',
        'Sesi Anda telah berakhir. Silakan masuk kembali untuk melanjutkan.',
        401,
        false,
        false,
        false,
      ),
      AppErrorCode.forbidden => (
        'Akses Ditolak',
        'Anda tidak memiliki hak akses untuk membuka halaman atau data ini.',
        403,
        false,
        false,
        true,
      ),
      AppErrorCode.notFound => (
        'Data Tidak Ditemukan',
        'Data yang Anda cari sudah tidak tersedia atau telah dihapus.',
        404,
        false,
        false,
        true,
      ),
      AppErrorCode.validation => (
        'Periksa Kembali Data',
        'Beberapa isian belum valid. Periksa kembali kolom yang ditandai lalu kirim ulang.',
        422,
        false,
        false,
        true,
      ),
      AppErrorCode.offline => (
        'Tidak Ada Koneksi Internet',
        'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda lalu coba lagi.',
        null,
        true,
        true,
        false,
      ),
      AppErrorCode.timeout => (
        'Waktu Koneksi Habis',
        'Server terlalu lama merespons. Silakan coba lagi untuk memeriksa status permintaan Anda.',
        null,
        true,
        true,
        false,
      ),
      AppErrorCode.serverError => (
        'Gangguan Server',
        'Server sedang mengalami gangguan. Silakan coba lagi beberapa saat lagi.',
        500,
        true,
        true,
        false,
      ),
      AppErrorCode.invalidResponse => (
        'Format Data Tidak Sesuai',
        'Data dari server tidak dapat dibaca dengan benar. Silakan coba lagi nanti.',
        null,
        true,
        false,
        false,
      ),
      AppErrorCode.unknown => (
        'Terjadi Kesalahan',
        fallbackMessage ??
            'Terjadi kesalahan saat memproses permintaan. Silakan coba lagi.',
        null,
        true,
        false,
        true,
      ),
    };

    final message =
        allowServerMessage &&
            serverMessage != null &&
            serverMessage.isNotEmpty
        ? serverMessage
        : defaultMessage;

    final resolvedFieldErrors = switch (code) {
      AppErrorCode.validation || AppErrorCode.unknown => fieldErrors,
      AppErrorCode.usernameTaken =>
        fieldErrors.containsKey('username')
            ? fieldErrors
            : Map<String, String>.unmodifiable({
                ...fieldErrors,
                'username': message,
              }),
      AppErrorCode.invalidJoinCode =>
        fieldErrors.isNotEmpty
            ? fieldErrors
            : Map<String, String>.unmodifiable({'code': message}),
      _ => const <String, String>{},
    };

    return AppFailure(
      code: code,
      title: title,
      message: message,
      statusCode: statusCode ?? defaultStatus,
      fieldErrors: resolvedFieldErrors,
      canRetry: canRetry,
      retrySameRequest: retrySame,
    );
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
      if (value is String && value.trim().isNotEmpty) return value.trim();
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

  // ponytail: hanya parse map `errors` (`{field: "msg" | ["msg"]}`); tambah parser list jika kontrak BE akhir memakai array.
  static Map<String, String> _extractFieldErrors(Map<String, Object?>? map) {
    final raw = map?['errors'];
    if (raw is! Map) return const {};

    final result = <String, String>{};
    for (final entry in raw.entries) {
      final key = entry.key.toString().trim();
      if (key.isEmpty) continue;
      final value = entry.value;
      final text = value is String
          ? value.trim()
          : (value is List && value.isNotEmpty)
          ? value.first?.toString().trim()
          : null;
      if (text != null && text.isNotEmpty) result[key] = text;
    }
    return result.isEmpty ? const {} : Map.unmodifiable(result);
  }
}
