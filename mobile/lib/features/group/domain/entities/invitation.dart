import 'package:equatable/equatable.dart';

enum InvitationStatus {
  pending('Menunggu'),
  accepted('Diterima'),
  revoked('Dicabut'),
  expired('Kedaluwarsa');

  const InvitationStatus(this.label);

  final String label;
}

/// Undangan yang dikirim Pengurus.
class Invitation extends Equatable {
  const Invitation({
    required this.id,
    required this.email,
    required this.status,
    required this.expiresAt,
  });

  final int id;
  final String email;
  final InvitationStatus status;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [id, email, status, expiresAt];
}

/// Isi undangan yang dilihat penerima sebelum menyetujui.
class InvitationPreview extends Equatable {
  const InvitationPreview({
    required this.groupId,
    required this.groupName,
    required this.expiresAt,
    this.invitedBy,
  });

  final int groupId;
  final String groupName;
  final String? invitedBy;
  final DateTime expiresAt;

  @override
  List<Object?> get props => [groupId, groupName, invitedBy, expiresAt];
}

/// Mengambil token dari tautan undangan atau dari token yang ditempel langsung.
String? invitationTokenFrom(String text) =>
    RegExp(r'\b[a-f0-9]{64}\b').firstMatch(text)?.group(0);
