import '../../../../core/network/api_client.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';

class GroupRemoteDataSource implements GroupRepository {
  const GroupRemoteDataSource({this.api = const ApiClient()});

  final ApiClient api;

  @override
  Future<List<Ukm>> getMyGroups() => api.sendJson(
    'GET',
    '/groups',
    (data) => [
      for (final json in data as List)
        Ukm(
          id: json['id'] as int,
          name: json['name'] as String,
          description: json['description'] as String?,
          role: _role(json['role']),
          memberCount: json['member_count'] as int,
        ),
    ],
  );

  @override
  Future<List<UkmMember>> getMembers(int groupId) => api.sendJson(
    'GET',
    '/groups/$groupId/members',
    (data) => [
      for (final json in data as List)
        UkmMember(
          userId: json['user_id'] as int,
          name: json['name'] as String,
          username: json['username'] as String?,
          nim: json['nim'] as String?,
          role: _role(json['role']),
        ),
    ],
  );

  @override
  Future<void> revokeMember({required int groupId, required int userId}) =>
      api.send(
        'PATCH',
        '/groups/$groupId/members/$userId',
        body: {'status': 'inactive'},
      );

  @override
  Future<JoinCode> getJoinCode(int groupId) => api.sendJson(
    'GET',
    '/groups/$groupId/join-code',
    (data) => JoinCode(
      groupId: data['group_id'] as int,
      code: data['join_code'] as String,
      displayCode: data['display_code'] as String,
    ),
  );

  // Kode dikirim lewat body supaya tidak tercatat di log URL.
  @override
  Future<JoinCodePreview> lookupJoinCode(String code) => api.sendJson(
    'POST',
    '/groups/lookup-code',
    (data) => JoinCodePreview(
      code: code,
      groupId: data['group_id'] as int,
      groupName: data['group_name'] as String,
      description: data['description'] as String?,
      isMember: data['is_member'] as bool,
      requestStatus: JoinRequestStatus.tryParse(data['request_status']),
    ),
    body: {'code': code},
  );

  @override
  Future<MyJoinRequest> submitJoinRequest(String code) => api.sendJson(
    'POST',
    '/group-join-requests',
    (data) => _myRequest(data as Map),
    body: {'code': code},
  );

  @override
  Future<List<MyJoinRequest>> getMyJoinRequests() => api.sendJson(
    'GET',
    '/me/group-join-requests',
    (data) => [for (final json in data as List) _myRequest(json as Map)],
  );

  @override
  Future<List<GroupJoinRequest>> getJoinRequests(int groupId) => api.sendJson(
    'GET',
    '/groups/$groupId/join-requests',
    (data) => [
      for (final json in data as List)
        GroupJoinRequest(
          id: json['id'] as int,
          userId: json['user_id'] as int,
          name: json['name'] as String,
          username: json['username'] as String?,
          nim: json['nim'] as String?,
          status: _status(json['status']),
          requestedAt: DateTime.parse(json['requested_at'] as String),
        ),
    ],
  );

  @override
  Future<void> decideJoinRequest({
    required int groupId,
    required int requestId,
    required bool approve,
  }) => api.send(
    'PATCH',
    '/groups/$groupId/join-requests/$requestId',
    body: {'status': approve ? 'approved' : 'rejected'},
  );

  static MyJoinRequest _myRequest(Map json) => MyJoinRequest(
    id: json['id'] as int,
    groupId: json['group_id'] as int,
    groupName: json['group_name'] as String,
    status: _status(json['status']),
    requestedAt: DateTime.parse(json['requested_at'] as String),
    decidedAt: switch (json['decided_at']) {
      final String value => DateTime.parse(value),
      _ => null,
    },
  );

  // Status yang tidak dikenal dianggap belum disetujui.
  static JoinRequestStatus _status(Object? raw) =>
      JoinRequestStatus.tryParse(raw) ?? JoinRequestStatus.pending;

  // Nilai yang tidak dikenal tidak boleh memberi tampilan Pengurus.
  static UkmRole _role(Object? raw) =>
      raw == 'pengurus_ukm' ? UkmRole.pengurus : UkmRole.anggota;
}
