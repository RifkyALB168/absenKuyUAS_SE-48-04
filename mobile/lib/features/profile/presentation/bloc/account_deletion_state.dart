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

  bool get isSubmitting => status == AccountDeletionStatus.submitting;

  bool get canSubmit =>
      consentChecked &&
      !isAlreadyRequested &&
      status != AccountDeletionStatus.submitting &&
      status != AccountDeletionStatus.submitted;

  bool get isAlreadyRequested => failure?.statusCode == 409;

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
