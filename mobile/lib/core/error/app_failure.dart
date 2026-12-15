import 'package:equatable/equatable.dart';

import 'app_error_code.dart';

/// Representasi error siap-tampil untuk layer `domain` dan `presentation`.
///
/// Menggunakan [Equatable] agar aman disimpan di state BLoC/Cubit dan mudah
/// diuji dengan `bloc_test`.
class AppFailure extends Equatable {
  const AppFailure({
    required this.code,
    required this.title,
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.canRetry = true,
    this.retrySameRequest = false,
  });

  final AppErrorCode code;
  final String title;
  final String message;
  final int? statusCode;

  /// Peta error per nama kolom form (mis. `{'email': 'Format email tidak valid'}`).
  final Map<String, String> fieldErrors;

  /// Menandakan apakah tombol "Coba Lagi" relevan ditampilkan ke pengguna.
  final bool canRetry;

  /// Menandakan percobaan ulang sebaiknya memakai kunci idempotensi yang sama
  /// agar tidak menggandakan aksi setelah timeout/putus koneksi (M4.6 & M9).
  final bool retrySameRequest;

  bool get isOffline => code == AppErrorCode.offline;
  bool get isUnauthorized => code == AppErrorCode.unauthorized;
  bool get isForbidden => code == AppErrorCode.forbidden;
  bool get isNotFound => code == AppErrorCode.notFound;
  bool get isTimeout => code == AppErrorCode.timeout;
  bool get isValidation => code == AppErrorCode.validation;
  bool get hasFieldErrors => fieldErrors.isNotEmpty;

  /// Mengambil pesan error spesifik untuk [field], atau `null` jika tidak ada.
  String? fieldError(String field) => fieldErrors[field];

  AppFailure copyWith({
    AppErrorCode? code,
    String? title,
    String? message,
    int? statusCode,
    Map<String, String>? fieldErrors,
    bool? canRetry,
    bool? retrySameRequest,
  }) {
    return AppFailure(
      code: code ?? this.code,
      title: title ?? this.title,
      message: message ?? this.message,
      statusCode: statusCode ?? this.statusCode,
      fieldErrors: fieldErrors ?? this.fieldErrors,
      canRetry: canRetry ?? this.canRetry,
      retrySameRequest: retrySameRequest ?? this.retrySameRequest,
    );
  }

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
