// Pilihan masuk di layar Login. Nilai `apiValue` dikirim sebagai `loginAs`.
enum LoginMode {
  anggota('anggota'),
  ukm('ukm');

  const LoginMode(this.apiValue);

  final String apiValue;
}

class UserModel {
  final int id;
  final String nama;
  final String username;

  // Null pada akun lama yang belum melengkapi NIM.
  final String? nim;

  const UserModel({
    required this.id,
    required this.nama,
    required this.username,
    this.nim,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: int.parse(json['id'].toString()),
      nama: json['nama'].toString(),
      username: json['username'].toString(),
      nim: json['nim']?.toString(),
    );
  }
}

enum MembershipRole { anggota, pengurus }

// Keanggotaan aktif pengguna pada satu UKM beserta haknya.
class MembershipModel {
  final int groupId;
  final String groupName;
  final MembershipRole role;

  const MembershipModel({
    required this.groupId,
    required this.groupName,
    required this.role,
  });

  bool get isPengurus => role == MembershipRole.pengurus;

  factory MembershipModel.fromJson(Map<String, dynamic> json) {
    return MembershipModel(
      groupId: int.parse(json['groupId'].toString()),
      groupName: json['groupName'].toString(),
      role: json['role'] == 'pengurus'
          ? MembershipRole.pengurus
          : MembershipRole.anggota,
    );
  }
}

// Isi `data` dari /auth/me dan /auth/login: profil + hak per UKM.
List<MembershipModel> parseMemberships(Object? raw) {
  if (raw is! List) return const [];

  return raw
      .whereType<Map>()
      .map((item) => MembershipModel.fromJson(Map<String, dynamic>.from(item)))
      .toList(growable: false);
}

class AuthProfile {
  final UserModel user;
  final List<MembershipModel> memberships;

  // True jika akun belum punya kode pemulihan pribadi yang aktif.
  final bool needsRecoveryCode;

  const AuthProfile({
    required this.user,
    required this.memberships,
    this.needsRecoveryCode = false,
  });

  // True jika akun Pengurus aktif di setidaknya satu UKM.
  bool get canManage => memberships.any((m) => m.isPengurus);
}
