import '../../../../core/network/api_client.dart';
import '../../domain/entities/invitation.dart';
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
          email: json['email'] as String,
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
  Future<List<Invitation>> getInvitations(int groupId) => api.sendJson(
    'GET',
    '/groups/$groupId/invitations',
    (data) => [
      for (final json in data as List)
        Invitation(
          id: json['id'] as int,
          email: json['email'] as String,
          status: InvitationStatus.values.byName(json['status'] as String),
          expiresAt: DateTime.parse(json['expires_at'] as String),
        ),
    ],
  );

  @override
  Future<void> invite({required int groupId, required String email}) =>
      api.send('POST', '/groups/$groupId/invitations', body: {'email': email});

  @override
  Future<void> revokeInvitation({
    required int groupId,
    required int invitationId,
  }) => api.send('DELETE', '/groups/$groupId/invitations/$invitationId');

  @override
  Future<InvitationPreview> previewInvitation(String token) => api.sendJson(
    'POST',
    '/invitations/preview',
    (data) => InvitationPreview(
      groupId: data['group_id'] as int,
      groupName: data['group_name'] as String,
      invitedBy: data['invited_by'] as String?,
      expiresAt: DateTime.parse(data['expires_at'] as String),
    ),
    body: {'token': token},
  );

  @override
  Future<void> acceptInvitation(String token) =>
      api.send('POST', '/invitations/accept', body: {'token': token});

  // Nilai yang tidak dikenal tidak boleh memberi tampilan Pengurus.
  static UkmRole _role(Object? raw) =>
      raw == 'pengurus_ukm' ? UkmRole.pengurus : UkmRole.anggota;
}
