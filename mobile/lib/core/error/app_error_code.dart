/// Kode error terstandar absenKuy sesuai PRD v1.0 (bagian 5 & 6).
///
/// Dipakai lintas layer (`data`, `domain`, `presentation`) agar penanganan
/// error konsisten di seluruh fitur (M1–M10, S1–S4).
enum AppErrorCode {
  // Kode bisnis presensi (PRD §6)
  outOfRange('OUT_OF_RANGE'),
  windowClosed('WINDOW_CLOSED'),
  mockedLocation('MOCKED_LOCATION'),
  alreadyAttended('ALREADY_ATTENDED'),
  inaccurateLocation('INACCURATE_LOCATION'),
  invalidPhoto('INVALID_PHOTO'),

  // Kode autentikasi, otorisasi, dan HTTP
  unauthorized('UNAUTHORIZED'),
  forbidden('FORBIDDEN'),
  notFound('NOT_FOUND'),
  validation('VALIDATION_ERROR'),
  serverError('SERVER_ERROR'),

  // Kode jaringan & klien
  offline('OFFLINE'),
  timeout('TIMEOUT'),
  invalidResponse('INVALID_RESPONSE'),
  unknown('UNKNOWN');

  const AppErrorCode(this.apiCode);

  /// Representasi string kode error dari kontrak API.
  final String apiCode;

  /// Memetakan string kode error dari respons API ke [AppErrorCode].
  /// Mengembalikan `null` jika kode tidak dikenali.
  static AppErrorCode? tryParse(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toUpperCase();
    if (normalized.isEmpty) return null;

    for (final code in AppErrorCode.values) {
      if (code.apiCode == normalized) return code;
    }

    return switch (normalized) {
      'UNAUTHENTICATED' ||
      'SESSION_EXPIRED' ||
      'TOKEN_EXPIRED' ||
      'INVALID_TOKEN' => AppErrorCode.unauthorized,
      'ACCESS_DENIED' || 'PERMISSION_DENIED' => AppErrorCode.forbidden,
      'RESOURCE_NOT_FOUND' => AppErrorCode.notFound,
      'INVALID_INPUT' ||
      'INVALID_STATUS' ||
      'VALIDATION_FAILED' ||
      'BAD_REQUEST' => AppErrorCode.validation,
      'INTERNAL_SERVER_ERROR' => AppErrorCode.serverError,
      _ => null,
    };
  }
}
