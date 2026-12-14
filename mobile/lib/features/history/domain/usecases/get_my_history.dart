import '../entities/attendance_history_item.dart';
import '../repositories/history_repository.dart';

class GetMyHistory {
  const GetMyHistory(this._repository);

  final HistoryRepository _repository;

  Future<List<AttendanceHistoryItem>> call({HistoryFilter? filter}) async {
    final items = await _repository.getMyHistory(filter: filter);
    return [...items]..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
  }
}
