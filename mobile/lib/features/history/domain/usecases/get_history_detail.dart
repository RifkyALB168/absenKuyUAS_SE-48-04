import '../entities/attendance_history_item.dart';
import '../repositories/history_repository.dart';

class GetHistoryDetail {
  const GetHistoryDetail(this._repository);

  final HistoryRepository _repository;

  Future<AttendanceHistoryDetail> call(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(id, 'id', 'ID riwayat tidak boleh kosong');
    }
    return _repository.getHistoryDetail(trimmed);
  }
}
