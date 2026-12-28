import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/repositories/group_repository.dart';
import 'groups_cubit.dart';

class MyJoinRequestsState extends Equatable {
  const MyJoinRequestsState({
    this.status = GroupLoadStatus.loading,
    this.requests = const [],
    this.failure,
  });

  final GroupLoadStatus status;
  final List<MyJoinRequest> requests;
  final AppFailure? failure;

  /// Permintaan yang belum menjadi keanggotaan aktif. Yang sudah disetujui
  /// tampil sebagai UKM di daftar keanggotaan.
  List<MyJoinRequest> get open =>
      requests.where((r) => r.status != JoinRequestStatus.approved).toList();

  bool get hasPending =>
      requests.any((r) => r.status == JoinRequestStatus.pending);

  @override
  List<Object?> get props => [status, requests, failure];
}

/// Status permintaan bergabung milik pemilik sesi.
class MyJoinRequestsCubit extends Cubit<MyJoinRequestsState> {
  MyJoinRequestsCubit(this._repository) : super(const MyJoinRequestsState());

  final GroupRepository _repository;
  int _refreshId = 0;

  Future<void> load() {
    emit(const MyJoinRequestsState());
    return refresh();
  }

  Future<void> refresh() async {
    final refreshId = ++_refreshId;
    try {
      final requests = await _repository.getMyJoinRequests();
      if (isClosed || refreshId != _refreshId) return;
      emit(
        MyJoinRequestsState(status: GroupLoadStatus.loaded, requests: requests),
      );
    } catch (error) {
      if (isClosed || refreshId != _refreshId) return;
      emit(
        MyJoinRequestsState(
          status: GroupLoadStatus.error,
          requests: state.requests,
          failure: ErrorMapper.fromException(error),
        ),
      );
    }
  }
}
