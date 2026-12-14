import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../datasources/history_remote_datasource.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  const HistoryRepositoryImpl(this._remoteDataSource);

  final HistoryRemoteDataSource _remoteDataSource;

  @override
  Future<List<AttendanceHistoryItem>> getMyHistory({HistoryFilter? filter}) =>
      _remoteDataSource.fetchMyHistory(filter: filter);

  @override
  Future<AttendanceHistoryDetail> getHistoryDetail(String id) =>
      _remoteDataSource.fetchHistoryDetail(id);
}

/// Fallback dummy sebelum backend Affan online agar UI tetap bisa didemokan.
class DummyHistoryRepository implements HistoryRepository {
  const DummyHistoryRepository();

  @override
  Future<List<AttendanceHistoryItem>> getMyHistory({
    HistoryFilter? filter,
  }) async {
    if (filter == null) return dummyHistoryItems;
    return dummyHistoryItems
        .where((item) => filter.matches(item.status))
        .toList();
  }

  @override
  Future<AttendanceHistoryDetail> getHistoryDetail(String id) async {
    return dummyHistoryItems.firstWhere(
      (item) => item.id == id,
      orElse: () => throw const HistoryApiException(
        'Data riwayat kehadiran tidak ditemukan.',
        statusCode: 404,
      ),
    );
  }
}
