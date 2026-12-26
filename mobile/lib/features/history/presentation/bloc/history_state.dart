import 'package:equatable/equatable.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/activity_score.dart';
import '../../domain/entities/attendance_history_item.dart';

enum HistoryLoadStatus { initial, loading, loaded, error }

class HistoryState extends Equatable {
  const HistoryState({
    this.status = HistoryLoadStatus.initial,
    this.items = const [],
    this.selectedFilter = HistoryFilter.semua,
    this.score,
    this.failure,
  });

  final HistoryLoadStatus status;
  final List<AttendanceHistoryItem> items;
  final HistoryFilter selectedFilter;
  final ActivityScore? score;
  final AppFailure? failure;

  List<AttendanceHistoryItem> get filteredItems =>
      items.where((item) => selectedFilter.matches(item.status)).toList();

  int _count(HistoryFilter filter) =>
      items.where((item) => filter.matches(item.status)).length;

  int get totalCount => items.length;
  int get hadirCount => _count(HistoryFilter.hadir);
  int get izinCount => _count(HistoryFilter.izin);
  int get ditolakCount => _count(HistoryFilter.ditolak);

  /// Memakai skor resmi server (S3, selaras M7) bila tersedia.
  double get attendanceRate {
    final s = score;
    if (s != null) return s.scorePercent ?? 0;
    return items.isEmpty ? 0 : (hadirCount / items.length) * 100;
  }

  HistoryState copyWith({
    HistoryLoadStatus? status,
    List<AttendanceHistoryItem>? items,
    HistoryFilter? selectedFilter,
    ActivityScore? score,
    bool clearScore = false,
    AppFailure? failure,
    bool clearError = false,
  }) {
    return HistoryState(
      status: status ?? this.status,
      items: items ?? this.items,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      score: clearScore ? null : (score ?? this.score),
      failure: clearError ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [status, items, selectedFilter, score, failure];
}
