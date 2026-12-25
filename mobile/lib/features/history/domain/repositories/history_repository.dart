import '../entities/activity_score.dart';
import '../entities/attendance_history_item.dart';

abstract class HistoryRepository {
  Future<List<AttendanceHistoryItem>> getMyHistory({HistoryFilter? filter});

  Future<AttendanceHistoryItem> getHistoryDetail(String id);

  Future<ActivityScore> getMyScore({int? groupId});
}
