import 'package:equatable/equatable.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/attendance_history_item.dart';

enum HistoryLoadStatus { initial, loading, loaded, error }

class HistoryState extends Equatable {
  const HistoryState({
    this.status = HistoryLoadStatus.initial,
    this.items = const [],
    this.selectedFilter = HistoryFilter.semua,
    this.failure,
  });

  final HistoryLoadStatus status;
  final List<AttendanceHistoryItem> items;
  final HistoryFilter selectedFilter;
  final AppFailure? failure;

  String? get errorMessage => failure?.message;

  List<AttendanceHistoryItem> get filteredItems =>
      items.where((item) => selectedFilter.matches(item.status)).toList();

  int _count(HistoryFilter filter) =>
      items.where((item) => filter.matches(item.status)).length;

  int get totalCount => items.length;
  int get hadirCount => _count(HistoryFilter.hadir);
  int get izinCount => _count(HistoryFilter.izin);
  int get ditolakCount => _count(HistoryFilter.ditolak);

  // ponytail: sementara dihitung dari daftar riwayat lokal; samakan pembilang/penyebut dengan M7 saat kontrak rekap disahkan.
  double get attendanceRate =>
      items.isEmpty ? 0 : (hadirCount / items.length) * 100;

  HistoryState copyWith({
    HistoryLoadStatus? status,
    List<AttendanceHistoryItem>? items,
    HistoryFilter? selectedFilter,
    AppFailure? failure,
    bool clearError = false,
  }) {
    return HistoryState(
      status: status ?? this.status,
      items: items ?? this.items,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      failure: clearError ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [status, items, selectedFilter, failure];
}
