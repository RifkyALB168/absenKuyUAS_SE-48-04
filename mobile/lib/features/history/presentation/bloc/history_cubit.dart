import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error_mapper.dart';
import '../../domain/entities/activity_score.dart';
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
      ActivityScore? score;
      try {
        score = await _repository.getMyScore();
      } catch (_) {
        // Skor bersifat pelengkap di tab Riwayat; jangan memblokir daftar.
      }
      final items = [...raw]
        ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      emit(
        state.copyWith(
          status: HistoryLoadStatus.loaded,
          items: items,
          score: score,
          clearScore: score == null,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: HistoryLoadStatus.error,
          failure: ErrorMapper.fromException(
            error,
            fallbackMessage:
                'Gagal memuat riwayat kehadiran. Silakan coba lagi.',
          ),
        ),
      );
    }
  }
}
