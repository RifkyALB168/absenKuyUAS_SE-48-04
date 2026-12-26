import 'dart:io';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

enum LeaveType {
  sakit('sakit', 'Sakit'),
  izin('izin', 'Izin Kepentingan');

  const LeaveType(this.key, this.label);

  final String key;
  final String label;
}

enum LeaveStatus {
  pending('izin_pending', 'Menunggu'),
  approved('izin_disetujui', 'Disetujui'),
  rejected('izin_ditolak', 'Ditolak');

  const LeaveStatus(this.key, this.label);

  /// Sama dengan status izin pada riwayat dan rekap.
  final String key;
  final String label;
}

/// Pengajuan izin yang ditinjau Pengurus UKM.
class LeaveRequest extends Equatable {
  const LeaveRequest({
    required this.id,
    required this.type,
    required this.reason,
    required this.status,
    required this.name,
    required this.username,
    required this.nim,
    required this.eventTitle,
    required this.windowOpen,
    required this.submittedAt,
  });

  final int id;
  final LeaveType type;
  final String reason;
  final LeaveStatus status;
  final String name;
  /// Null jika akun sudah dihapus.
  final String? username;

  /// Null jika akun lama belum melengkapi NIM.
  final String? nim;
  final String eventTitle;
  final DateTime windowOpen;
  final DateTime submittedAt;

  @override
  List<Object?> get props => [
    id,
    type,
    reason,
    status,
    name,
    username,
    nim,
    eventTitle,
    windowOpen,
    submittedAt,
  ];
}

abstract class LeaveRepository {
  /// [requestId] yang sama aman dikirim ulang setelah koneksi terputus.
  Future<void> submit({
    required String eventId,
    required LeaveType type,
    required String reason,
    required File evidence,
    required String requestId,
  });

  /// Pengajuan satu UKM, yang menunggu lebih dulu. Khusus Pengurus.
  Future<List<LeaveRequest>> getLeaves(int groupId);

  Future<Uint8List> getEvidence(int leaveId);

  /// [status] harus [LeaveStatus.approved] atau [LeaveStatus.rejected].
  Future<void> decide(int leaveId, LeaveStatus status);
}
