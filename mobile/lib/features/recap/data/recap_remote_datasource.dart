import 'dart:typed_data';

import '../../../core/error/error.dart';
import '../../../core/network/api_client.dart';
import '../../event/data/datasources/event_remote_data_source.dart';
import '../../event/data/models/event_model.dart';
import '../domain/recap.dart';
import '../domain/recap_repository.dart';

class RecapRemoteDataSource implements RecapRepository {
  const RecapRemoteDataSource({this.api = const ApiClient()});

  final ApiClient api;

  @override
  Future<List<RecapEvent>> getEvents(int groupId) async {
    final source = EventRemoteDataSource(
      baseUrl: Uri.parse(api.baseUrl),
      accessToken: api.accessToken,
      client: api.client,
    );
    try {
      final events = await source.getGroupEvents('$groupId');
      return [
        for (final event in events)
          RecapEvent(
            id: event.id,
            title: event.title,
            windowOpen: event.windowOpen,
            windowClose: event.windowClose,
            latitude: event.latitude,
            longitude: event.longitude,
            radiusMeters: event.radiusMeters,
            address: event.address,
          ),
      ]..sort((a, b) => b.windowOpen.compareTo(a.windowOpen));
    } on EventRemoteFailure catch (error) {
      final statusCode = error.statusCode;
      throw statusCode == null
          ? ErrorMapper.fromException(error, fallbackMessage: error.message)
          : ErrorMapper.fromHttpResponse(statusCode, {
              'code': error.code,
              'message': error.message,
            });
    } on EventParseException catch (error) {
      throw ErrorMapper.fromException(FormatException('$error'));
    }
  }

  @override
  Future<Recap> getRecap(String eventId) =>
      api.sendJson('GET', '/events/$eventId/attendances', (data) {
        final event = data['event'];
        final summary = data['summary'];
        return Recap(
          event: RecapEvent(
            id: '${event['id']}',
            title: event['title'] as String,
            windowOpen: DateTime.parse(event['window_open'] as String),
            windowClose: DateTime.parse(event['window_close'] as String),
            latitude: (event['lat'] as num?)?.toDouble(),
            longitude: (event['lng'] as num?)?.toDouble(),
            radiusMeters: (event['radius_m'] as num?)?.toInt(),
            address: event['address'] as String?,
          ),
          counts: {
            for (final status in RecapStatus.values)
              status: summary[status.key] as int,
          },
          total: summary['total'] as int,
          participants: [
            for (final json in data['participants'] as List) _participant(json),
          ],
        );
      });

  static RecapParticipant _participant(dynamic json) {
    final recordedAt = json['recorded_at'] as String?;
    final location = json['location'];
    return RecapParticipant(
      userId: json['user_id'] as int,
      name: json['name'] as String,
      username: json['username'] as String?,
      nim: json['nim'] as String?,
      status: RecapStatus.fromKey(json['status'] as String),
      attendanceId: json['attendance_id'] as int?,
      recordedAt: recordedAt == null ? null : DateTime.parse(recordedAt),
      location: location == null
          ? null
          : RecapLocation(
              latitude: (location['lat'] as num).toDouble(),
              longitude: (location['lng'] as num).toDouble(),
              distanceMeters: (location['distance_m'] as num).toDouble(),
              accuracyMeters: (location['accuracy_m'] as num).toDouble(),
              isMocked: location['is_mocked'] as bool,
            ),
      hasPhoto: json['has_photo'] as bool,
    );
  }

  @override
  Future<({String name, Uint8List bytes})> getCsv(String eventId) async {
    final response = await api.send('GET', '/events/$eventId/attendances.csv');
    // Server hanya memakai huruf, angka, dan tanda hubung pada nama file.
    final name = RegExp(r'filename="([\w-]+\.csv)"')
        .firstMatch(response.headers['content-disposition'] ?? '')
        ?.group(1);
    return (name: name ?? 'rekap-$eventId.csv', bytes: response.bodyBytes);
  }

  @override
  Future<Uint8List> getPhoto(String eventId, int attendanceId) async {
    final response = await api.send(
      'GET',
      '/events/$eventId/attendances/$attendanceId/photo',
    );
    return response.bodyBytes;
  }
}
