import 'package:equatable/equatable.dart';

enum UkmRole {
  anggota('Anggota'),
  pengurus('Pengurus');

  const UkmRole(this.label);

  final String label;
}

/// UKM yang diikuti atau dikelola pemilik sesi.
class Ukm extends Equatable {
  const Ukm({
    required this.id,
    required this.name,
    required this.role,
    required this.memberCount,
    this.description,
  });

  final int id;
  final String name;
  final String? description;
  final UkmRole role;
  final int memberCount;

  bool get isManaged => role == UkmRole.pengurus;

  @override
  List<Object?> get props => [id, name, description, role, memberCount];
}

class UkmMember extends Equatable {
  const UkmMember({
    required this.userId,
    required this.name,
    required this.username,
    required this.nim,
    required this.role,
  });

  final int userId;
  final String name;
  /// Null jika akun sudah dihapus.
  final String? username;

  /// Null jika akun lama belum melengkapi NIM.
  final String? nim;
  final UkmRole role;

  /// Akses Pengurus hanya diubah Admin di server.
  bool get canBeRevoked => role == UkmRole.anggota;

  @override
  List<Object?> get props => [userId, name, username, nim, role];
}
