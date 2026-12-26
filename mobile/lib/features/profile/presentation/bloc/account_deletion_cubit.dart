import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/deletion_request.dart';
import '../../domain/repositories/profile_repository.dart';
import 'account_deletion_state.dart';

class AccountDeletionCubit extends Cubit<AccountDeletionState> {
  AccountDeletionCubit(this._repository) : super(const AccountDeletionState());

  final ProfileRepository _repository;

  void setConsent(bool checked) {
    if (state.isSubmitting || state.isScheduled) {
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

  /// Menampilkan jadwal yang sudah ada saat layar dibuka. Kegagalan jaringan
  /// diabaikan: server mempertahankan jadwal lama bila permintaan diulang.
  Future<void> load() async {
    try {
      final result = await _repository.getDeletionStatus();
      if (isClosed || state.isSubmitting || !result.isScheduled) return;
      emit(
        state.copyWith(status: AccountDeletionStatus.submitted, result: result),
      );
    } catch (error) {
      final failure = ErrorMapper.fromException(error);
      if (isClosed || state.isSubmitting || !failure.isUnauthorized) return;
      emit(
        state.copyWith(status: AccountDeletionStatus.error, failure: failure),
      );
    }
  }

  Future<void> submit({required String recoveryCode}) async {
    if (!state.canSubmit) return;
    await _run(
      () => _repository.submitDeletionRequest(recoveryCode: recoveryCode),
      success: AccountDeletionStatus.submitted,
      fallbackMessage:
          'Gagal mengirim permintaan penghapusan akun. Silakan coba lagi.',
    );
  }

  Future<void> cancel() async {
    if (state.isSubmitting || !state.isScheduled) return;
    await _run(
      () async {
        await _repository.cancelDeletionRequest();
        return const DeletionRequestResult();
      },
      success: AccountDeletionStatus.initial,
      fallbackMessage:
          'Gagal membatalkan penghapusan akun. Silakan coba lagi.',
    );
  }

  Future<void> _run(
    Future<DeletionRequestResult> Function() action, {
    required AccountDeletionStatus success,
    required String fallbackMessage,
  }) async {
    emit(
      state.copyWith(
        status: AccountDeletionStatus.submitting,
        clearError: true,
      ),
    );
    try {
      final result = await action();
      if (isClosed) return;
      emit(
        state.copyWith(status: success, result: result, consentChecked: false),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: AccountDeletionStatus.error,
          failure: _failureOf(error, fallbackMessage),
        ),
      );
    }
  }

  /// Pesan bawaan kode pemulihan ditulis untuk reset kata sandi.
  static AppFailure _failureOf(Object error, String fallbackMessage) {
    final failure = ErrorMapper.fromException(
      error,
      fallbackMessage: fallbackMessage,
    );
    if (failure.code != AppErrorCode.recoveryFailed) return failure;
    return AppFailure(
      code: failure.code,
      title: 'Kode Pemulihan Tidak Valid',
      message:
          'Kode pemulihan salah atau sudah dipakai. Buat kode baru di '
          'Profil > Kode Pemulihan Pribadi.',
      statusCode: failure.statusCode,
      canRetry: false,
    );
  }
}
