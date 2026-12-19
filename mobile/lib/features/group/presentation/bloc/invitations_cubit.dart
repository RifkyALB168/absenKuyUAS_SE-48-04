import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/repositories/group_repository.dart';
import 'groups_cubit.dart';

class InvitationsState extends Equatable {
  const InvitationsState({
    this.status = GroupLoadStatus.loading,
    this.invitations = const [],
    this.revokingId,
    this.failure,
  });

  final GroupLoadStatus status;
  final List<Invitation> invitations;

  /// Undangan yang pencabutannya sedang diproses.
  final int? revokingId;
  final AppFailure? failure;

  @override
  List<Object?> get props => [status, invitations, revokingId, failure];
}

class InvitationsCubit extends Cubit<InvitationsState> {
  InvitationsCubit(this._repository, this.groupId)
    : super(const InvitationsState());

  final GroupRepository _repository;
  final int groupId;

  Future<void> load() {
    emit(const InvitationsState());
    return refresh();
  }

  Future<void> refresh() async {
    try {
      final invitations = await _repository.getInvitations(groupId);
      if (isClosed) return;
      emit(
        InvitationsState(
          status: GroupLoadStatus.loaded,
          invitations: invitations,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      final failure = ErrorMapper.fromException(error);
      emit(
        InvitationsState(
          status: GroupLoadStatus.error,
          // Email undangan tidak boleh tertinggal setelah hak akses hilang.
          invitations: failure.isForbidden || failure.isUnauthorized
              ? const []
              : state.invitations,
          failure: failure,
        ),
      );
    }
  }

  /// Mengembalikan `null` jika server menyatakan email undangan terkirim.
  Future<AppFailure?> invite(String email) =>
      _run(() => _repository.invite(groupId: groupId, email: email));

  Future<AppFailure?> revoke(Invitation invitation) {
    emit(
      InvitationsState(
        status: state.status,
        invitations: state.invitations,
        revokingId: invitation.id,
        failure: state.failure,
      ),
    );
    return _run(
      () => _repository.revokeInvitation(
        groupId: groupId,
        invitationId: invitation.id,
      ),
    );
  }

  // Daftar selalu dibaca ulang: aksi yang gagal karena timeout bisa saja sudah
  // tercatat, dan undangan baru mencabut undangan lama untuk email yang sama.
  Future<AppFailure?> _run(Future<void> Function() action) async {
    AppFailure? failure;
    try {
      await action();
    } catch (error) {
      failure = ErrorMapper.fromException(error);
    }
    if (!isClosed) await refresh();
    return failure;
  }
}
