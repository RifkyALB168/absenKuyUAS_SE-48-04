import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/repositories/group_repository.dart';
import 'groups_cubit.dart';

class JoinRequestsState extends Equatable {
  const JoinRequestsState({
    this.status = GroupLoadStatus.loading,
    this.requests = const [],
    this.decidingId,
    this.failure,
  });

  final GroupLoadStatus status;

  /// Permintaan yang masih menunggu keputusan.
  final List<GroupJoinRequest> requests;

  /// Permintaan yang keputusannya sedang dikirim.
  final int? decidingId;
  final AppFailure? failure;

  @override
  List<Object?> get props => [status, requests, decidingId, failure];
}

/// Antrean permintaan bergabung untuk Pengurus UKM [groupId] (KHA-02).
class JoinRequestsCubit extends Cubit<JoinRequestsState> {
  JoinRequestsCubit(this._repository, this.groupId)
    : super(const JoinRequestsState());

  final GroupRepository _repository;
  final int groupId;

  Future<void> load() {
    emit(const JoinRequestsState());
    return refresh();
  }

  Future<void> refresh() async {
    try {
      final requests = await _repository.getJoinRequests(groupId);
      if (isClosed) return;
      emit(
        JoinRequestsState(status: GroupLoadStatus.loaded, requests: requests),
      );
    } catch (error) {
      if (isClosed) return;
      final failure = ErrorMapper.fromException(error);
      emit(
        JoinRequestsState(
          status: GroupLoadStatus.error,
          // Data pemohon tidak boleh tertinggal setelah hak akses hilang.
          requests: failure.isForbidden || failure.isUnauthorized
              ? const []
              : state.requests,
          failure: failure,
        ),
      );
    }
  }

  /// Mengembalikan `null` jika server mencatat keputusan.
  Future<AppFailure?> decide(
    GroupJoinRequest request, {
    required bool approve,
  }) async {
    emit(
      JoinRequestsState(
        status: state.status,
        requests: state.requests,
        decidingId: request.id,
        failure: state.failure,
      ),
    );

    AppFailure? failure;
    try {
      await _repository.decideJoinRequest(
        groupId: groupId,
        requestId: request.id,
        approve: approve,
      );
    } catch (error) {
      failure = ErrorMapper.fromException(error);
    }
    if (isClosed) return failure;

    // Daftar selalu dibaca ulang: keputusan yang terputus bisa saja sudah
    // tercatat, dan Pengurus lain bisa memutuskan permintaan yang sama.
    emit(
      JoinRequestsState(
        status: state.status,
        requests: failure == null
            ? state.requests.where((r) => r.id != request.id).toList()
            : state.requests,
        failure: state.failure,
      ),
    );
    await refresh();
    return failure;
  }
}
