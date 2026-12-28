// Pilihan masuk di layar Login. Nilai `apiValue` dikirim sebagai `loginAs`.
enum LoginMode {
  anggota('anggota'),
  ukm('ukm');

  const LoginMode(this.apiValue);

  final String apiValue;
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.nama,
    required this.username,
    this.nim,
  });

  final int id;
  final String nama;
  final String username;

  // Null pada akun lama yang belum melengkapi NIM.
  final String? nim;
}

enum MembershipRole { anggota, pengurus }

enum AccountRole { anggota, pengurus }

// Keanggotaan aktif pengguna pada satu UKM beserta haknya.
class Membership {
  const Membership({
    required this.groupId,
    required this.groupName,
    required this.role,
  });

  final int groupId;
  final String groupName;
  final MembershipRole role;

  bool get isPengurus => role == MembershipRole.pengurus;
}

// Profil akun beserta hak per UKM.
class AuthProfile {
  final AuthUser user;
  final List<Membership> memberships;

  // True jika akun belum punya kode pemulihan pribadi yang aktif.
  final bool needsRecoveryCode;
  final AccountRole? accountRole;

  const AuthProfile({
    required this.user,
    required this.memberships,
    this.needsRecoveryCode = false,
    this.accountRole,
  });

  // True jika akun Pengurus aktif di setidaknya satu UKM.
  bool get canManage => memberships.any((m) => m.isPengurus);
  bool get isPengurusAccount =>
      accountRole == AccountRole.pengurus || canManage;
}

class AuthLoginResult {
  const AuthLoginResult({
    required this.token,
    required this.user,
    required this.loginAs,
    this.expiresAt,
    this.memberships = const [],
    this.accountRole,
  });

  final String token;
  final String? expiresAt;
  final AuthUser user;
  final LoginMode loginAs;
  final List<Membership> memberships;
  final AccountRole? accountRole;
  bool get canManage => memberships.any((m) => m.isPengurus);
  bool get isPengurusAccount =>
      accountRole == AccountRole.pengurus || canManage;
}

class AuthRegistration {
  const AuthRegistration({required this.user, required this.recoveryCode});

  final AuthUser user;

  // Hanya dikirim sekali oleh server. Jangan disimpan atau dicatat di log.
  final String recoveryCode;
}

class AuthRefreshResult {
  const AuthRefreshResult({required this.token, this.expiresAt});

  final String token;
  final String? expiresAt;
}
