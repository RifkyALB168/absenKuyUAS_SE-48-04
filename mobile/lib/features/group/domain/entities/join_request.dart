import 'package:equatable/equatable.dart';

/// Panjang Kode UKM permanen dari server (KHA-02).
const joinCodeLength = 8;

/// Huruf dan angka yang dipakai server, tanpa karakter mirip (0/O, 1/I/L).
const joinCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// Menyeragamkan masukan pengguna seperti server: huruf besar tanpa spasi atau
/// tanda hubung. Mengembalikan `null` jika bentuknya pasti bukan Kode UKM.
String? normalizeJoinCode(String text) {
  final code = text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  if (code.length != joinCodeLength) return null;
  for (final char in code.split('')) {
    if (!joinCodeAlphabet.contains(char)) return null;
  }
  return code;
}

enum JoinRequestStatus {
  pending('Menunggu'),
  approved('Disetujui'),
  rejected('Ditolak');

  const JoinRequestStatus(this.label);

  final String label;

  static JoinRequestStatus? tryParse(Object? raw) =>
      JoinRequestStatus.values.where((s) => s.name == raw).firstOrNull;
}

/// Kode UKM yang dilihat Pengurus.
class JoinCode extends Equatable {
  const JoinCode({
    required this.groupId,
    required this.code,
    required this.displayCode,
  });

  final int groupId;
  final String code;

  /// Bentuk `ABCD-EFGH` untuk dibacakan atau ditampilkan.
  final String displayCode;

  @override
  List<Object?> get props => [groupId, code, displayCode];
}

/// Hasil pencarian kode sebelum pengguna mengonfirmasi permintaan.
class JoinCodePreview extends Equatable {
  const JoinCodePreview({
    required this.code,
    required this.groupId,
    required this.groupName,
    required this.isMember,
    this.description,
    this.requestStatus,
  });

  /// Kode yang sudah dinormalisasi, dipakai lagi saat mengirim permintaan.
  final String code;
  final int groupId;
  final String groupName;
  final String? description;
  final bool isMember;
  final JoinRequestStatus? requestStatus;

  bool get isPending => requestStatus == JoinRequestStatus.pending;

  @override
  List<Object?> get props => [
    code,
    groupId,
    groupName,
    description,
    isMember,
    requestStatus,
  ];
}

/// Permintaan bergabung milik pemilik sesi.
class MyJoinRequest extends Equatable {
  const MyJoinRequest({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.status,
    required this.requestedAt,
    this.decidedAt,
  });

  final int id;
  final int groupId;
  final String groupName;
  final JoinRequestStatus status;
  final DateTime requestedAt;
  final DateTime? decidedAt;

  @override
  List<Object?> get props => [
    id,
    groupId,
    groupName,
    status,
    requestedAt,
    decidedAt,
  ];
}

/// Permintaan bergabung yang ditinjau Pengurus.
class GroupJoinRequest extends Equatable {
  const GroupJoinRequest({
    required this.id,
    required this.userId,
    required this.name,
    required this.username,
    required this.nim,
    required this.status,
    required this.requestedAt,
  });

  final int id;
  final int userId;
  final String name;

  /// Null jika akun sudah dihapus.
  final String? username;

  /// Null jika akun lama belum melengkapi NIM.
  final String? nim;
  final JoinRequestStatus status;
  final DateTime requestedAt;

  @override
  List<Object?> get props => [id, userId, name, username, nim, status, requestedAt];
}
