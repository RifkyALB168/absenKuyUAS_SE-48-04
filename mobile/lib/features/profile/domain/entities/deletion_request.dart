import 'package:equatable/equatable.dart';

/// Status penghapusan akun di server (AFF-06, DAN-05).
class DeletionRequestResult extends Equatable {
  const DeletionRequestResult({this.executeAfter});

  /// Waktu akun dihapus. `null` jika tidak ada penghapusan yang dijadwalkan.
  final DateTime? executeAfter;

  bool get isScheduled => executeAfter != null;

  @override
  List<Object?> get props => [executeAfter];
}
