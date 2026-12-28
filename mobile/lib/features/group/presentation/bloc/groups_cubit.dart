import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';

enum GroupLoadStatus { loading, loaded, error }

class GroupsState extends Equatable {
  const GroupsState({
    this.status = GroupLoadStatus.loading,
    this.groups = const [],
    this.selectedId,
    this.failure,
  });

  final GroupLoadStatus status;
  final List<Ukm> groups;
  final int? selectedId;
  final AppFailure? failure;

  /// UKM yang sedang dipakai sebagai konteks. Jika pilihan sebelumnya sudah
  /// tidak ada di server, jatuh ke UKM pertama.
  Ukm? get active => _selectedIn(groups);

  List<Ukm> get managed => groups.where((group) => group.isManaged).toList();

  Ukm? get activeManaged => _selectedIn(managed);

  Ukm? _selectedIn(List<Ukm> options) =>
      options.where((group) => group.id == selectedId).firstOrNull ??
      options.firstOrNull;

  @override
  List<Object?> get props => [status, groups, selectedId, failure];
}

/// Daftar UKM pemilik sesi dan UKM yang sedang aktif.
class GroupsCubit extends Cubit<GroupsState> {
  GroupsCubit(this._repository, {int? selectedId})
    : super(GroupsState(selectedId: selectedId));

  final GroupRepository _repository;
  int _refreshId = 0;

  Future<void> load() {
    emit(GroupsState(selectedId: state.selectedId));
    return refresh();
  }

  Future<void> refresh() async {
    final refreshId = ++_refreshId;
    try {
      final groups = await _repository.getMyGroups();
      if (isClosed || refreshId != _refreshId) return;
      emit(
        GroupsState(
          status: GroupLoadStatus.loaded,
          groups: groups,
          selectedId: state.selectedId,
        ),
      );
    } catch (error) {
      if (isClosed || refreshId != _refreshId) return;
      emit(
        GroupsState(
          status: GroupLoadStatus.error,
          groups: state.groups,
          selectedId: state.selectedId,
          failure: ErrorMapper.fromException(error),
        ),
      );
    }
  }

  void select(int groupId) => emit(
    GroupsState(
      status: state.status,
      groups: state.groups,
      selectedId: groupId,
      failure: state.failure,
    ),
  );
}
