import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import 'history_state.dart';

class HistoryCubit extends Cubit<HistoryState> {
  HistoryCubit(this._repository) : super(const HistoryState());

  final HistoryRepository _repository;

  Future<void> loadHistory() => _fetch(showLoading: true);

  Future<void> refresh() => _fetch(showLoading: false);

  void selectFilter(HistoryFilter filter) {
    if (filter == state.selectedFilter) return;
    emit(state.copyWith(selectedFilter: filter));
  }

  Future<void> _fetch({required bool showLoading}) async {
    if (showLoading) {
      emit(state.copyWith(status: HistoryLoadStatus.loading, clearError: true));
    }
    try {
      final raw = await _repository.getMyHistory();
      final items = [...raw]
        ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      emit(
        state.copyWith(
          status: HistoryLoadStatus.loaded,
          items: items,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: HistoryLoadStatus.error,
          errorMessage: _friendlyMessage(error),
        ),
      );
    }
  }

  String _friendlyMessage(Object error) {
    final text = error.toString().replaceFirst('Exception: ', '').trim();
    return text.isEmpty
        ? 'Gagal memuat riwayat kehadiran. Silakan coba lagi.'
        : text;
  }
}
