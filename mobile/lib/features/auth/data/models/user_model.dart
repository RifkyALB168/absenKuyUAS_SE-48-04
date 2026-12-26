import '../../domain/entities/auth_user.dart';

// Bentuk JSON `data.user` dan `data.memberships` dari /auth/*.
class UserModel extends AuthUser {
  const UserModel({
    required super.id,
    required super.nama,
    required super.username,
    super.nim,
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

class MembershipModel extends Membership {
  const MembershipModel({
    required super.groupId,
    required super.groupName,
    required super.role,
  });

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

List<Membership> parseMemberships(Object? raw) {
  if (raw is! List) return const [];

  return raw
      .whereType<Map>()
      .map((item) => MembershipModel.fromJson(Map<String, dynamic>.from(item)))
      .toList(growable: false);
}
