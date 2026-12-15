import 'app_error_code.dart';

/// Exception terstruktur untuk layer `data` (API, penyimpanan lokal, parsing).
///
/// DataSource melempar [AppException], lalu Cubit/BLoC atau repository
/// memetakannya menjadi [AppFailure] melalui `ErrorMapper.fromException`.
class AppException implements Exception {
  const AppException({
    required this.code,
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.details = const {},
    this.retrySameRequest = false,
    this.cause,
  });

  const AppException.offline({
    this.message =
        'Tidak ada koneksi internet. Periksa jaringan Anda lalu coba lagi.',
    this.cause,
  }) : code = AppErrorCode.offline,
       statusCode = null,
       fieldErrors = const {},
       details = const {},
       retrySameRequest = true;

  const AppException.timeout({
    this.message = 'Server terlalu lama merespons. Silakan coba lagi.',
    this.cause,
  }) : code = AppErrorCode.timeout,
       statusCode = null,
       fieldErrors = const {},
       details = const {},
       retrySameRequest = true;

  const AppException.unauthorized({
    this.message = 'Sesi Anda telah berakhir. Silakan masuk kembali.',
    this.cause,
  }) : code = AppErrorCode.unauthorized,
       statusCode = 401,
       fieldErrors = const {},
       details = const {},
       retrySameRequest = false;

  const AppException.forbidden({
    this.message = 'Anda tidak memiliki akses untuk tindakan atau data ini.',
    this.cause,
  }) : code = AppErrorCode.forbidden,
       statusCode = 403,
       fieldErrors = const {},
       details = const {},
       retrySameRequest = false;

  const AppException.notFound({
    this.message = 'Data yang dicari tidak ditemukan.',
    this.cause,
  }) : code = AppErrorCode.notFound,
       statusCode = 404,
       fieldErrors = const {},
       details = const {},
       retrySameRequest = false;

  final AppErrorCode code;
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;
  final Map<String, Object?> details;

  /// Bernilai `true` jika permintaan aman diulang memakai idempotency key
  /// yang sama (mis. timeout atau koneksi terputus pada presensi M4.6).
  final bool retrySameRequest;

  final Object? cause;

  @override
  String toString() => message;
}
