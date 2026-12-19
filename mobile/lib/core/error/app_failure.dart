import 'package:equatable/equatable.dart';

import 'app_error_code.dart';

/// Representasi error tunggal untuk layer `data`, `domain`, dan `presentation`.
///
/// Mengimplementasikan [Exception] agar bisa langsung dilempar oleh DataSource
/// sekaligus disimpan di state BLoC/Cubit tanpa kelas wrapper terpisah.
class AppFailure extends Equatable implements Exception {
  const AppFailure({
    required this.code,
    required this.title,
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.canRetry = true,
    this.retrySameRequest = false,
  });

  const AppFailure.offline({
    this.message =
        'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda lalu coba lagi.',
  }) : code = AppErrorCode.offline,
       title = 'Tidak Ada Koneksi Internet',
       statusCode = null,
       fieldErrors = const {},
       canRetry = true,
       retrySameRequest = true;

  const AppFailure.timeout({
    this.message =
        'Server terlalu lama merespons. Silakan coba lagi untuk memeriksa status permintaan Anda.',
  }) : code = AppErrorCode.timeout,
       title = 'Waktu Koneksi Habis',
       statusCode = null,
       fieldErrors = const {},
       canRetry = true,
       retrySameRequest = true;

  const AppFailure.unauthorized({
    this.message =
        'Sesi Anda telah berakhir. Silakan masuk kembali untuk melanjutkan.',
  }) : code = AppErrorCode.unauthorized,
       title = 'Sesi Berakhir',
       statusCode = 401,
       fieldErrors = const {},
       canRetry = false,
       retrySameRequest = false;

  const AppFailure.forbidden({
    this.message =
        'Anda tidak memiliki hak akses untuk membuka halaman atau data ini.',
  }) : code = AppErrorCode.forbidden,
       title = 'Akses Ditolak',
       statusCode = 403,
       fieldErrors = const {},
       canRetry = false,
       retrySameRequest = false;

  const AppFailure.notFound({
    this.message =
        'Data yang Anda cari sudah tidak tersedia atau telah dihapus.',
  }) : code = AppErrorCode.notFound,
       title = 'Data Tidak Ditemukan',
       statusCode = 404,
       fieldErrors = const {},
       canRetry = false,
       retrySameRequest = false;

  final AppErrorCode code;
  final String title;
  final String message;
  final int? statusCode;

  /// Peta error per nama kolom form (mis. `{'email': 'Format email tidak valid'}`).
  final Map<String, String> fieldErrors;

  /// Menandakan apakah tombol "Coba Lagi" relevan ditampilkan ke pengguna.
  final bool canRetry;

  /// Menandakan percobaan ulang aman memakai kunci idempotensi yang sama
  /// agar tidak menggandakan aksi setelah timeout/putus koneksi (M4.6 & M9).
  final bool retrySameRequest;

  bool get isOffline => code == AppErrorCode.offline;
  bool get isUnauthorized => code == AppErrorCode.unauthorized;
  bool get isForbidden => code == AppErrorCode.forbidden;
  bool get isNotFound => code == AppErrorCode.notFound;

  /// Mengambil pesan error spesifik untuk [field], atau `null` jika tidak ada.
  String? fieldError(String field) => fieldErrors[field];

  @override
  String toString() => message;

  @override
  List<Object?> get props => [
    code,
    title,
    message,
    statusCode,
    fieldErrors,
    canRetry,
    retrySameRequest,
  ];
}
