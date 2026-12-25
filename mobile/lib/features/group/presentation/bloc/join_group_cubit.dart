import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/repositories/group_repository.dart';

enum JoinGroupStep { input, lookingUp, confirm, submitting, submitted }

class JoinGroupState extends Equatable {
  const JoinGroupState(this.step, {this.preview, this.request, this.failure});

  final JoinGroupStep step;

  /// Nama UKM yang ditemukan dari kode, ditampilkan sebelum konfirmasi.
  final JoinCodePreview? preview;

  /// Permintaan yang tersimpan di server setelah konfirmasi.
  final MyJoinRequest? request;
  final AppFailure? failure;

  bool get isBusy =>
      step == JoinGroupStep.lookingUp || step == JoinGroupStep.submitting;

  @override
  List<Object?> get props => [step, preview, request, failure];
}

/// Alur Gabung UKM: masukkan kode, lihat nama UKM, lalu konfirmasi (KHA-02).
class JoinGroupCubit extends Cubit<JoinGroupState> {
  JoinGroupCubit(this._repository)
    : super(const JoinGroupState(JoinGroupStep.input));

  final GroupRepository _repository;

  /// Mencari UKM dari [code] yang sudah dinormalisasi. Tidak membuat
  /// permintaan apa pun.
  Future<void> lookup(String code) async {
    emit(const JoinGroupState(JoinGroupStep.lookingUp));
    try {
      final preview = await _repository.lookupJoinCode(code);
      if (isClosed) return;
      emit(JoinGroupState(JoinGroupStep.confirm, preview: preview));
    } catch (error) {
      if (isClosed) return;
      emit(
        JoinGroupState(
          JoinGroupStep.input,
          failure: ErrorMapper.fromException(error),
        ),
      );
    }
  }

  Future<void> submit() async {
    final preview = state.preview;
    if (preview == null) return;
    emit(JoinGroupState(JoinGroupStep.submitting, preview: preview));
    try {
      final request = await _repository.submitJoinRequest(preview.code);
      if (isClosed) return;
      emit(
        JoinGroupState(
          JoinGroupStep.submitted,
          preview: preview,
          request: request,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      // Pratinjau tetap tampil supaya pengguna bisa mencoba lagi.
      emit(
        JoinGroupState(
          JoinGroupStep.confirm,
          preview: preview,
          failure: ErrorMapper.fromException(error),
        ),
      );
    }
  }

  /// Kembali ke isian kode, mis. untuk memasukkan kode UKM lain.
  void reset() => emit(const JoinGroupState(JoinGroupStep.input));
}
