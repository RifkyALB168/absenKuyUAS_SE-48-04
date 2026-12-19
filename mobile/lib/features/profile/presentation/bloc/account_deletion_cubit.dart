import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/repositories/profile_repository.dart';
import 'account_deletion_state.dart';

class AccountDeletionCubit extends Cubit<AccountDeletionState> {
  AccountDeletionCubit(this._repository) : super(const AccountDeletionState());

  final ProfileRepository _repository;

  void setConsent(bool checked) {
    if (state.isSubmitting || state.status == AccountDeletionStatus.submitted) {
      return;
    }
    emit(
      state.copyWith(
        consentChecked: checked,
        status: state.status == AccountDeletionStatus.error
            ? AccountDeletionStatus.initial
            : state.status,
        clearError: true,
      ),
    );
  }

  Future<void> submit({String? reason}) async {
    if (!state.canSubmit) return;

    emit(
      state.copyWith(
        status: AccountDeletionStatus.submitting,
        clearError: true,
      ),
    );

    try {
      final result = await _repository.submitDeletionRequest(reason: reason);
      emit(
        state.copyWith(
          status: AccountDeletionStatus.submitted,
          result: result,
          clearError: true,
        ),
      );
    } catch (error) {
      final mapped = ErrorMapper.fromException(
        error,
        fallbackMessage:
            'Gagal mengirim permintaan penghapusan akun. Silakan coba lagi.',
      );
      final failure = mapped.statusCode == 409
          ? AppFailure(
              code: mapped.code,
              title: 'Permintaan Sudah Diajukan',
              message: mapped.message.isNotEmpty &&
                      mapped.message !=
                          'Gagal mengirim permintaan penghapusan akun. Silakan coba lagi.'
                  ? mapped.message
                  : 'Permintaan penghapusan akun Anda sudah tercatat dan sedang diproses.',
              statusCode: 409,
              canRetry: false,
            )
          : mapped;

      emit(
        state.copyWith(
          status: AccountDeletionStatus.error,
          failure: failure,
        ),
      );
    }
  }
}
