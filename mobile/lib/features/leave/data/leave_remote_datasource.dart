import 'dart:io';
import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../domain/leave.dart';

class LeaveRemoteDataSource implements LeaveRepository {
  const LeaveRemoteDataSource({this.api = const ApiClient()});

  final ApiClient api;

  @override
  Future<void> submit({
    required String eventId,
    required LeaveType type,
    required String reason,
    required File evidence,
    required String requestId,
  }) => api.upload(
    '/events/$eventId/leaves',
    fields: {'type': type.key, 'reason': reason},
    fileField: 'evidence',
    file: evidence,
    requestId: requestId,
  );

  @override
  Future<List<LeaveRequest>> getLeaves(int groupId) => api.sendJson(
    'GET',
    '/groups/$groupId/leaves',
    (data) => [
      for (final json in data as List)
        LeaveRequest(
          id: json['id'] as int,
          type: LeaveType.values.singleWhere((v) => v.key == json['type']),
          reason: json['reason'] as String,
          status: LeaveStatus.values.singleWhere(
            (v) => v.key == json['status'],
          ),
          name: json['name'] as String,
          username: json['username'] as String?,
          nim: json['nim'] as String?,
          eventTitle: json['event_title'] as String,
          windowOpen: DateTime.parse(json['window_open'] as String),
          submittedAt: DateTime.parse(json['submitted_at'] as String),
        ),
    ],
  );

  @override
  Future<Uint8List> getEvidence(int leaveId) async =>
      (await api.send('GET', '/leaves/$leaveId/evidence')).bodyBytes;

  @override
  Future<void> decide(int leaveId, LeaveStatus status) =>
      api.send('PATCH', '/leaves/$leaveId', body: {'status': status.key});
}
