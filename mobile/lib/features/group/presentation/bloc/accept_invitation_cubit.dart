import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/repositories/group_repository.dart';

enum AcceptInvitationStatus { loading, ready, accepting, accepted, error }

class AcceptInvitationState extends Equatable {
  const AcceptInvitationState(this.status, {this.preview, this.failure});

  final AcceptInvitationStatus status;
  final InvitationPreview? preview;
  final AppFailure? failure;

  @override
  List<Object?> get props => [status, preview, failure];
}

class AcceptInvitationCubit extends Cubit<AcceptInvitationState> {
  AcceptInvitationCubit(this._repository, this._token)
    : super(const AcceptInvitationState(AcceptInvitationStatus.loading));

  final GroupRepository _repository;
  final String _token;

  Future<void> load() async {
    emit(const AcceptInvitationState(AcceptInvitationStatus.loading));
    try {
      final preview = await _repository.previewInvitation(_token);
      if (isClosed) return;
      emit(
        AcceptInvitationState(AcceptInvitationStatus.ready, preview: preview),
      );
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> accept() async {
    final preview = state.preview;
    emit(
      AcceptInvitationState(AcceptInvitationStatus.accepting, preview: preview),
    );
    try {
      await _repository.acceptInvitation(_token);
      if (isClosed) return;
      emit(
        AcceptInvitationState(
          AcceptInvitationStatus.accepted,
          preview: preview,
        ),
      );
    } catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    if (isClosed) return;
    emit(
      AcceptInvitationState(
        AcceptInvitationStatus.error,
        failure: ErrorMapper.fromException(error),
      ),
    );
  }
}
