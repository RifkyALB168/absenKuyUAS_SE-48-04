import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/constants/api_config.dart';
import '../../../../core/error/error.dart';
import '../../../../data/database/database_helper.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';

class GroupRemoteDataSource implements GroupRepository {
  const GroupRemoteDataSource({
    this.baseUrl = apiBaseUrl,
    this.accessToken = _sessionToken,
    this.client,
  });

  final String baseUrl;
  final Future<String?> Function() accessToken;
  final http.Client? client;

  static Future<String?> _sessionToken() async {
    final session = await DatabaseHelper.instance.getSession();
    return session?['token']?.toString();
  }

  @override
  Future<List<Ukm>> getMyGroups() async => _parseList(
    await _send('GET', '/groups'),
    (json) => Ukm(
      id: json['id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      role: _role(json['role']),
      memberCount: json['member_count'] as int,
    ),
  );

  @override
  Future<List<UkmMember>> getMembers(int groupId) async => _parseList(
    await _send('GET', '/groups/$groupId/members'),
    (json) => UkmMember(
      userId: json['user_id'] as int,
      name: json['name'] as String,
      email: json['email'] as String,
      role: _role(json['role']),
    ),
  );

  @override
  Future<void> revokeMember({required int groupId, required int userId}) =>
      _send(
        'PATCH',
        '/groups/$groupId/members/$userId',
        body: {'status': 'inactive'},
      );

  @override
  Future<List<Invitation>> getInvitations(int groupId) async => _parseList(
    await _send('GET', '/groups/$groupId/invitations'),
    (json) => Invitation(
      id: json['id'] as int,
      email: json['email'] as String,
      status: InvitationStatus.values.byName(json['status'] as String),
      expiresAt: DateTime.parse(json['expires_at'] as String),
    ),
  );

  @override
  Future<void> invite({required int groupId, required String email}) =>
      _send('POST', '/groups/$groupId/invitations', body: {'email': email});

  @override
  Future<void> revokeInvitation({
    required int groupId,
    required int invitationId,
  }) => _send('DELETE', '/groups/$groupId/invitations/$invitationId');

  @override
  Future<InvitationPreview> previewInvitation(String token) async {
    final payload = await _send(
      'POST',
      '/invitations/preview',
      body: {'token': token},
    );
    return _parse(() {
      final json = (payload as Map<String, dynamic>)['data'];
      return InvitationPreview(
        groupId: json['group_id'] as int,
        groupName: json['group_name'] as String,
        invitedBy: json['invited_by'] as String?,
        expiresAt: DateTime.parse(json['expires_at'] as String),
      );
    });
  }

  @override
  Future<void> acceptInvitation(String token) =>
      _send('POST', '/invitations/accept', body: {'token': token});

  // Nilai yang tidak dikenal tidak boleh memberi tampilan Pengurus.
  static UkmRole _role(Object? raw) =>
      raw == 'pengurus_ukm' ? UkmRole.pengurus : UkmRole.anggota;

  List<T> _parseList<T>(
    Object? payload,
    T Function(Map<String, dynamic> json) parse,
  ) => _parse(() {
    final data = (payload as Map<String, dynamic>)['data'] as List;
    return [for (final item in data) parse(item as Map<String, dynamic>)];
  });

  // TypeError dan ArgumentError berarti bentuk respons tidak sesuai kontrak.
  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on Error {
      throw const FormatException('Format data UKM tidak valid.');
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) throw const AppFailure.unauthorized();

    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
    }

    final transport = client ?? http.Client();
    try {
      final response = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ErrorMapper.fromHttpResponse(response.statusCode, response.body);
      }
      return jsonDecode(response.body);
    } catch (error) {
      throw ErrorMapper.fromException(error);
    } finally {
      if (client == null) transport.close();
    }
  }
}
