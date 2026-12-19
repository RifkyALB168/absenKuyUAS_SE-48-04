import 'package:equatable/equatable.dart';

/// Status permintaan penghapusan akun (DAN-05).
class DeletionRequestResult extends Equatable {
  const DeletionRequestResult({
    required this.id,
    required this.status,
    required this.requestedAt,
    this.reason,
  });

  final String id;
  final String status;
  final DateTime requestedAt;
  final String? reason;

  @override
  List<Object?> get props => [id, status, requestedAt, reason];
}
