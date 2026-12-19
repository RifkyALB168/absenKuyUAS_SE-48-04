/// Kode error terstandar absenKuy sesuai PRD v1.0 (bagian 5 & 6).
///
/// Dipakai lintas layer (`data`, `domain`, `presentation`) agar penanganan
/// error konsisten di seluruh fitur (M1–M10, S1–S4).
enum AppErrorCode {
  outOfRange('OUT_OF_RANGE'),
  windowClosed('WINDOW_CLOSED'),
  mockedLocation('MOCKED_LOCATION'),
  alreadyAttended('ALREADY_ATTENDED'),

  unauthorized('UNAUTHORIZED'),
  forbidden('FORBIDDEN'),
  notFound('NOT_FOUND'),
  validation('VALIDATION_ERROR'),
  serverError('SERVER_ERROR'),

  offline('OFFLINE'),
  timeout('TIMEOUT'),
  invalidResponse('INVALID_RESPONSE'),
  unknown('UNKNOWN');

  const AppErrorCode(this.apiCode);

  /// Representasi string kode error dari kontrak API.
  final String apiCode;

  /// Memetakan string kode error dari respons API ke [AppErrorCode].
  static AppErrorCode? tryParse(String? raw) {
    if (raw == null) return null;
    final normalized = raw.trim().toUpperCase();
    if (normalized.isEmpty) return null;

    for (final code in AppErrorCode.values) {
      if (code.apiCode == normalized) return code;
    }

    return switch (normalized) {
      'UNAUTHENTICATED' => AppErrorCode.unauthorized,
      'INVALID_STATUS' => AppErrorCode.validation,
      _ => null,
    };
  }
}
