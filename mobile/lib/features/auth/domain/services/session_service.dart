import '../entities/auth_user.dart';
import '../auth_access_policy.dart';
import '../repositories/auth_repository.dart';

// Penyimpanan sesi yang dibutuhkan SessionService (diimplementasi
// DatabaseHelper).
abstract class SessionStorage {
  Future<Map<String, dynamic>?> getSession();

  Future<void> saveSession({
    required String token,
    required int userId,
    required String nama,
    required String username,
    String? nim,
    String? expiresAt,
    String loginMode,
    bool persistent,
  });

  Future<void> updateProfile({
    required String nama,
    required String username,
    required String? nim,
  });

  Future<void> replaceToken({required String token, String? expiresAt});

  Future<void> clearSession();
}

enum SessionStatus {
  // Tidak ada sesi tersimpan.
  none,

  // Server mengonfirmasi sesi sah.
  valid,

  // Sesi dicabut, kedaluwarsa, atau akun tidak aktif. Sesi lokal sudah dihapus.
  invalid,

  // Server tidak terjangkau. Sesi lokal dipertahankan untuk percobaan berikutnya.
  unreachable,
}

class SessionCheck {
  const SessionCheck({
    required this.status,
    this.loginMode = LoginMode.anggota,
    this.profile,
    this.error,
  });

  final SessionStatus status;
  final LoginMode loginMode;

  // Hanya terisi jika status == valid.
  final AuthProfile? profile;
  final AuthApiException? error;
}

// Memulihkan sesi saat aplikasi dibuka: memvalidasi ke server, memperbarui
// metadata lokal, dan membedakan sesi tidak valid dari gangguan jaringan.
class SessionService {
  SessionService({
    required this.storage,
    required this.repository,
    DateTime Function()? now,
    this.refreshWindow = const Duration(days: 2),
  }) : _now = now ?? DateTime.now;

  final SessionStorage storage;
  final AuthRepository repository;
  final DateTime Function() _now;

  // Token diperbarui jika sisa masa berlakunya kurang dari ini.
  final Duration refreshWindow;

  Future<SessionCheck> restore() async {
    final session = await storage.getSession();

    if (session == null) {
      return const SessionCheck(status: SessionStatus.none);
    }

    final token = session['token']?.toString() ?? '';
    final cachedMode = _modeFrom(session['login_mode']);

    if (token.isEmpty) {
      await storage.clearSession();
      return const SessionCheck(status: SessionStatus.invalid);
    }

    // Sesi yang sudah lewat masa berlaku tidak perlu bertanya ke server.
    final expiresAt = DateTime.tryParse(
      session['expires_at']?.toString() ?? '',
    );
    if (expiresAt != null && !expiresAt.isAfter(_now())) {
      await storage.clearSession();
      return const SessionCheck(status: SessionStatus.invalid);
    }

    try {
      final profile = await repository.getProfile(token);

      final accessFailure = loginAccessFailure(
        cachedMode,
        isPengurusAccount: profile.isPengurusAccount,
        canManage: profile.canManage,
      );
      if (accessFailure != null) {
        try {
          await repository.logout(token);
        } on AuthApiException {
          // Metadata dan token lokal tetap dihapus bila server tidak terjangkau.
        }
        await storage.clearSession();
        return SessionCheck(
          status: SessionStatus.invalid,
          error: accessFailure,
        );
      }

      await storage.updateProfile(
        nama: profile.user.nama,
        username: profile.user.username,
        nim: profile.user.nim,
      );

      await _refreshIfNeeded(token, expiresAt);

      return SessionCheck(
        status: SessionStatus.valid,
        loginMode: cachedMode,
        profile: profile,
      );
    } on AuthApiException catch (error) {
      if (error.isSessionRejected) {
        await storage.clearSession();
        return SessionCheck(status: SessionStatus.invalid, error: error);
      }

      // Jaringan putus, timeout, 5xx, 429, atau respons tak dikenal: sesi
      // belum terbukti salah, jadi tidak dihapus.
      return SessionCheck(status: SessionStatus.unreachable, error: error);
    }
  }

  Future<void> _refreshIfNeeded(String token, DateTime? expiresAt) async {
    if (expiresAt == null) return;
    if (expiresAt.difference(_now()) > refreshWindow) return;

    try {
      final renewed = await repository.refresh(token);
      await storage.replaceToken(
        token: renewed.token,
        expiresAt: renewed.expiresAt,
      );
    } on AuthApiException catch (error) {
      // Token dicabut di antara dua permintaan, mis. karena reset kata sandi.
      if (error.isSessionRejected) rethrow;
      // Token lama masih sah; coba lagi pada pembukaan berikutnya.
    }
  }

  // Keluar: cabut di server bila bisa, lalu selalu hapus sesi lokal.
  Future<void> logout() async {
    final session = await storage.getSession();
    final token = session?['token']?.toString();

    if (token != null && token.isNotEmpty) {
      try {
        await repository.logout(token);
      } on AuthApiException {
        // Sesi lokal tetap dihapus; token server akan kedaluwarsa sendiri.
      }
    }

    await storage.clearSession();
  }

  static LoginMode _modeFrom(Object? value) =>
      value?.toString() == LoginMode.ukm.apiValue
      ? LoginMode.ukm
      : LoginMode.anggota;
}
