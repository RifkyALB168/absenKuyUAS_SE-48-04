import 'package:equatable/equatable.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/deletion_request.dart';

enum AccountDeletionStatus { initial, submitting, submitted, error }

class AccountDeletionState extends Equatable {
  const AccountDeletionState({
    this.consentChecked = false,
    this.status = AccountDeletionStatus.initial,
    this.failure,
    this.result,
  });

  final bool consentChecked;
  final AccountDeletionStatus status;
  final AppFailure? failure;
  final DeletionRequestResult? result;

  /// Mengirim permintaan atau membatalkan jadwal.
  bool get isSubmitting => status == AccountDeletionStatus.submitting;

  bool get canSubmit =>
      consentChecked &&
      status != AccountDeletionStatus.submitting &&
      !isScheduled;

  /// Penghapusan sudah dijadwalkan di server dan masih dapat dibatalkan.
  bool get isScheduled => result?.isScheduled ?? false;

  AccountDeletionState copyWith({
    bool? consentChecked,
    AccountDeletionStatus? status,
    AppFailure? failure,
    DeletionRequestResult? result,
    bool clearError = false,
  }) {
    return AccountDeletionState(
      consentChecked: consentChecked ?? this.consentChecked,
      status: status ?? this.status,
      failure: clearError ? null : (failure ?? this.failure),
      result: result ?? this.result,
    );
  }

  @override
  List<Object?> get props => [consentChecked, status, failure, result];
}
