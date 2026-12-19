import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import 'groups_cubit.dart';

class MembersState extends Equatable {
  const MembersState({
    this.status = GroupLoadStatus.loading,
    this.members = const [],
    this.revokingId,
    this.failure,
  });

  final GroupLoadStatus status;
  final List<UkmMember> members;

  /// Anggota yang pencabutannya sedang diproses.
  final int? revokingId;
  final AppFailure? failure;

  @override
  List<Object?> get props => [status, members, revokingId, failure];
}

class MembersCubit extends Cubit<MembersState> {
  MembersCubit(this._repository, this.groupId) : super(const MembersState());

  final GroupRepository _repository;
  final int groupId;

  Future<void> load() {
    emit(const MembersState());
    return refresh();
  }

  Future<void> refresh() async {
    try {
      final members = await _repository.getMembers(groupId);
      if (isClosed) return;
      emit(MembersState(status: GroupLoadStatus.loaded, members: members));
    } catch (error) {
      if (isClosed) return;
      final failure = ErrorMapper.fromException(error);
      emit(
        MembersState(
          status: GroupLoadStatus.error,
          // Data anggota tidak boleh tertinggal setelah hak akses hilang.
          members: failure.isForbidden || failure.isUnauthorized
              ? const []
              : state.members,
          failure: failure,
        ),
      );
    }
  }

  /// Mengembalikan `null` jika server menyatakan akses sudah dicabut.
  Future<AppFailure?> revoke(UkmMember member) async {
    emit(
      MembersState(
        status: state.status,
        members: state.members,
        revokingId: member.userId,
        failure: state.failure,
      ),
    );

    AppFailure? failure;
    try {
      await _repository.revokeMember(groupId: groupId, userId: member.userId);
    } catch (error) {
      failure = ErrorMapper.fromException(error);
    }
    if (isClosed) return failure;

    emit(
      MembersState(
        status: state.status,
        members: failure == null
            ? state.members.where((m) => m.userId != member.userId).toList()
            : state.members,
        failure: state.failure,
      ),
    );
    // Daftar di layar sudah tidak sesuai server, mis. hak Pengurus dicabut.
    if (failure != null &&
        (failure.isForbidden || failure.isNotFound || failure.isUnauthorized)) {
      await refresh();
    }
    return failure;
  }
}
