import 'entities/auth_user.dart';
import 'repositories/auth_repository.dart';

AuthApiException? loginAccessFailure(
  LoginMode mode, {
  required bool isPengurusAccount,
  required bool canManage,
}) {
  if (mode == LoginMode.anggota && isPengurusAccount) {
    return const AuthApiException(
      'Akun Pengurus harus masuk melalui pilihan UKM.',
      statusCode: 403,
      code: 'LOGIN_MODE_MISMATCH',
    );
  }
  if (mode == LoginMode.ukm && !canManage) {
    return const AuthApiException(
      'Akun ini tidak memiliki akses Pengurus UKM yang aktif.',
      statusCode: 403,
      code: 'NOT_PENGURUS',
    );
  }
  return null;
}
