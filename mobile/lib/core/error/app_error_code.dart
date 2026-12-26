/// Kode error terstandar absenKuy sesuai PRD v1.2 (bagian 5, 6, dan 11).
///
/// Dipakai lintas layer (`data`, `domain`, `presentation`) agar penanganan
/// error konsisten di seluruh fitur (M1–M10, S1–S4).
enum AppErrorCode {
  outOfRange('OUT_OF_RANGE'),
  windowClosed('WINDOW_CLOSED'),
  mockedLocation('MOCKED_LOCATION'),
  alreadyAttended('ALREADY_ATTENDED'),

  usernameTaken('USERNAME_TAKEN'),
  invalidJoinCode('INVALID_JOIN_CODE'),
  groupInactive('GROUP_INACTIVE'),
  joinRequestPending('JOIN_REQUEST_PENDING'),
  joinRequestRejected('JOIN_REQUEST_REJECTED'),
  recoveryFailed('RECOVERY_FAILED'),
  tooManyRequests('TOO_MANY_REQUESTS'),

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
      'UNAUTHENTICATED' ||
      'AUTH_REQUIRED' ||
      'SESSION_INVALID' => AppErrorCode.unauthorized,
      'ACCOUNT_INACTIVE' ||
      'GROUP_ACCESS_DENIED' ||
      'PENGURUS_REQUIRED' ||
      'ATTENDANCE_FORBIDDEN' => AppErrorCode.forbidden,
      'INVALID_STATUS' => AppErrorCode.validation,
      'USERNAME_EXISTS' || 'DUPLICATE_USERNAME' => AppErrorCode.usernameTaken,
      'JOIN_CODE_INVALID' ||
      'JOIN_CODE_NOT_FOUND' ||
      'UKM_CODE_INVALID' => AppErrorCode.invalidJoinCode,
      'GROUP_SUSPENDED' ||
      'UKM_INACTIVE' ||
      'UKM_SUSPENDED' => AppErrorCode.groupInactive,
      'JOIN_REQUEST_EXISTS' ||
      'ALREADY_REQUESTED' => AppErrorCode.joinRequestPending,
      'INVALID_RECOVERY_CODE' ||
      'RECOVERY_CODE_INVALID' ||
      'RECOVERY_INVALID' ||
      'RECOVERY_CODE_USED' ||
      'RECOVERY_CODE_EXPIRED' ||
      'RESET_FAILED' => AppErrorCode.recoveryFailed,
      'RATE_LIMITED' || 'RATE_LIMIT_EXCEEDED' => AppErrorCode.tooManyRequests,
      _ => null,
    };
  }
}
