import 'package:equatable/equatable.dart';

import '../../domain/entities/attendance_history_item.dart';

enum HistoryLoadStatus { initial, loading, loaded, error }

class HistoryState extends Equatable {
  const HistoryState({
    this.status = HistoryLoadStatus.initial,
    this.items = const [],
    this.selectedFilter = HistoryFilter.semua,
    this.errorMessage,
  });

  final HistoryLoadStatus status;
  final List<AttendanceHistoryItem> items;
  final HistoryFilter selectedFilter;
  final String? errorMessage;

  List<AttendanceHistoryItem> get filteredItems =>
      items.where((item) => selectedFilter.matches(item.status)).toList();

  bool get isEmpty =>
      status == HistoryLoadStatus.loaded && filteredItems.isEmpty;

  int get totalCount => items.length;

  int get hadirCount =>
      items.where((item) => HistoryFilter.hadir.matches(item.status)).length;

  int get izinCount =>
      items.where((item) => HistoryFilter.izin.matches(item.status)).length;

  int get ditolakCount =>
      items.where((item) => HistoryFilter.ditolak.matches(item.status)).length;

  // ponytail: sementara dihitung dari daftar riwayat lokal; samakan pembilang/penyebut dengan M7 saat kontrak rekap disahkan.
  double get attendanceRate =>
      items.isEmpty ? 0 : (hadirCount / items.length) * 100;

  HistoryState copyWith({
    HistoryLoadStatus? status,
    List<AttendanceHistoryItem>? items,
    HistoryFilter? selectedFilter,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HistoryState(
      status: status ?? this.status,
      items: items ?? this.items,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, items, selectedFilter, errorMessage];
}
