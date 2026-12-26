import '../entities/auth_user.dart';

// Kegagalan operasi autentikasi, dari jaringan maupun penolakan server.
class AuthApiException implements Exception {
  const AuthApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;

  // Kode error stabil dari backend, mis. NOT_PENGURUS atau SESSION_INVALID.
  final String? code;

  // True jika permintaan gagal sebelum ada jawaban server (jaringan putus,
  // timeout). Berbeda dari sesi yang ditolak server.
  final bool isNetworkError;

  // Hanya penolakan eksplisit dari server yang mengakhiri sesi. Kata sandi
  // salah juga berstatus 401, tetapi sesinya masih sah.
  bool get isSessionRejected {
    if (isNetworkError) return false;
    if (statusCode == 401) return code != 'INVALID_CREDENTIALS';
    return statusCode == 403 && code == 'ACCOUNT_INACTIVE';
  }

  @override
  String toString() => message;
}

// Kontrak autentikasi. Implementasi HTTP: `HttpAuthRepository` di layer data.
abstract interface class AuthRepository {
  // Registrasi akun baru. Server hanya membuat akun Anggota.
  Future<AuthRegistration> register({
    required String nama,
    required String username,
    required String nim,
    required String password,
  });

  // Mode UKM hanya berhasil untuk akun dengan hak Pengurus aktif.
  Future<AuthLoginResult> login(
    String username,
    String password, {
    LoginMode mode = LoginMode.anggota,
  });

  // Memvalidasi token dan mengambil profil beserta hak per UKM.
  Future<AuthProfile> getProfile(String token);

  // Melengkapi NIM akun lama. NIM yang sudah terisi tidak dapat diubah.
  Future<AuthUser> completeNim(String token, String nim);

  // Mengganti kata sandi dengan kode pemulihan sekali pakai. Server mencabut
  // semua sesi akun, jadi pengguna perlu masuk lagi.
  Future<void> resetPassword({
    required String username,
    required String code,
    required String newPassword,
  });

  // Membuat kode pemulihan baru; kode lama langsung hangus.
  Future<String> createRecoveryCode(String token, String password);

  // Menukar token yang masih sah dengan token baru; token lama dicabut.
  Future<AuthRefreshResult> refresh(String token);

  // Mencabut sesi di server. Pemanggil tetap menghapus sesi lokal.
  Future<void> logout(String token);
}
