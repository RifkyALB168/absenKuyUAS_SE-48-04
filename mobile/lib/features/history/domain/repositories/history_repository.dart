import '../entities/attendance_history_item.dart';

abstract class HistoryRepository {
  Future<List<AttendanceHistoryItem>> getMyHistory({HistoryFilter? filter});

  Future<AttendanceHistoryDetail> getHistoryDetail(String id);
}
