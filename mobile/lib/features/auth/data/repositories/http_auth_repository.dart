import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/constants/api_config.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository({
    this.baseUrl = apiBaseUrl,
    this.client,
  });

  final String baseUrl;
  final http.Client? client;

  @override
  Future<AuthRegistration> register({
    required String nama,
    required String username,
    required String nim,
    required String password,
  }) async {
    final payload = await _request(
      'POST',
      '/auth/register',
      body: {
        'nama': nama.trim(),
        'username': username.trim(),
        'nim': nim.trim(),
        'password': password,
      },
      expectedStatusCode: 201,
    );

    final data = payload['data'];

    if (data is! Map ||
        data['user'] is! Map ||
        data['recoveryCode'] is! String) {
      throw const AuthApiException(
        'Format respons registrasi tidak valid.',
      );
    }

    return AuthRegistration(
      user: UserModel.fromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      ),
      recoveryCode: data['recoveryCode'] as String,
    );
  }

  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    LoginMode mode = LoginMode.anggota,
  }) async {
    final payload = await _request(
      'POST',
      '/auth/login',
      body: {
        'username': username.trim(),
        'password': password,
        'loginAs': mode.apiValue,
      },
      expectedStatusCode: 200,
    );

    final data = payload['data'];

    if (data is! Map ||
        data['token'] is! String ||
        data['user'] is! Map) {
      throw const AuthApiException(
        'Format respons login tidak valid.',
      );
    }

    return AuthLoginResult(
      token: data['token'] as String,
      user: UserModel.fromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      ),
      loginAs: data['loginAs'] == LoginMode.ukm.apiValue
          ? LoginMode.ukm
          : LoginMode.anggota,
      expiresAt: data['expiresAt'] is String ? data['expiresAt'] as String : null,
      memberships: parseMemberships(data['memberships']),
      accountRole: _accountRole(data['accountRole']),
    );
  }

  @override
  Future<AuthProfile> getProfile(String token) async {
    final payload = await _request(
      'GET',
      '/auth/me',
      token: token,
      expectedStatusCode: 200,
    );

    final data = payload['data'];

    if (data is! Map || data['user'] is! Map) {
      throw const AuthApiException(
        'Format respons profil pengguna tidak valid.',
      );
    }

    return AuthProfile(
      user: UserModel.fromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      ),
      memberships: parseMemberships(data['memberships']),
      accountRole: _accountRole(data['accountRole']),
      needsRecoveryCode: data['needsRecoveryCode'] == true,
    );
  }

  @override
  Future<AuthUser> completeNim(String token, String nim) async {
    final payload = await _request(
      'PATCH',
      '/auth/me',
      token: token,
      body: {'nim': nim.trim()},
      expectedStatusCode: 200,
    );

    final data = payload['data'];

    if (data is! Map || data['user'] is! Map) {
      throw const AuthApiException('Format respons profil tidak valid.');
    }

    return UserModel.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }

  @override
  Future<void> resetPassword({
    required String username,
    required String code,
    required String newPassword,
  }) async {
    await _request(
      'POST',
      '/auth/reset-password',
      body: {
        'username': username.trim(),
        'code': code.trim(),
        'password': newPassword,
      },
      expectedStatusCode: 200,
    );
  }

  @override
  Future<String> createRecoveryCode(String token, String password) async {
    final payload = await _request(
      'POST',
      '/auth/recovery-code',
      token: token,
      body: {'password': password},
      expectedStatusCode: 200,
    );

    final data = payload['data'];

    if (data is! Map || data['recoveryCode'] is! String) {
      throw const AuthApiException('Format respons kode pemulihan tidak valid.');
    }

    return data['recoveryCode'] as String;
  }

  @override
  Future<AuthRefreshResult> refresh(String token) async {
    final payload = await _request(
      'POST',
      '/auth/refresh',
      token: token,
      expectedStatusCode: 200,
    );

    final data = payload['data'];

    if (data is! Map || data['token'] is! String) {
      throw const AuthApiException('Format respons pembaruan sesi tidak valid.');
    }

    return AuthRefreshResult(
      token: data['token'] as String,
      expiresAt: data['expiresAt'] is String ? data['expiresAt'] as String : null,
    );
  }

  @override
  Future<void> logout(String token) async {
    await _request(
      'POST',
      '/auth/logout',
      token: token,
      expectedStatusCode: 200,
    );
  }

  // Mengirim request ke backend dan menerjemahkan kegagalannya.
  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
    required int expectedStatusCode,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final transport = client ?? http.Client();

    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    try {
      final encodedBody = body == null ? null : jsonEncode(body);
      final request = switch (method) {
        'GET' => transport.get(uri, headers: headers),
        'PATCH' => transport.patch(uri, headers: headers, body: encodedBody),
        _ => transport.post(uri, headers: headers, body: encodedBody),
      };

      final response = await request.timeout(const Duration(seconds: 15));
      final decoded = _decode(response.body);

      if (response.statusCode == expectedStatusCode) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }

        throw const AuthApiException(
          'Format respons server tidak valid.',
        );
      }

      throw _failure(response.statusCode, decoded);
    } on SocketException {
      throw const AuthApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const AuthApiException(
        'Server tidak merespons. Silakan coba lagi.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw const AuthApiException(
        'Koneksi ke server terputus.',
        isNetworkError: true,
      );
    } finally {
      if (client == null) {
        transport.close();
      }
    }
  }

  // Respons lama belum menyertakan jenis akun; hak aktif tetap diperiksa.
  AccountRole? _accountRole(Object? value) => switch (value) {
    'anggota' => AccountRole.anggota,
    'pengurus' => AccountRole.pengurus,
    _ => null,
  };

  // Mengubah respons JSON menjadi object.
  Object? _decode(String body) {
    if (body.trim().isEmpty) return null;

    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  // Menangani pesan dan kode error dari backend.
  AuthApiException _failure(int statusCode, Object? decoded) {
    final map = decoded is Map<String, dynamic> ? decoded : null;
    final serverMessage = map?['message']?.toString();

    return AuthApiException(
      serverMessage?.isNotEmpty == true
          ? serverMessage!
          : 'Permintaan gagal. Silakan coba lagi.',
      statusCode: statusCode,
      code: map?['code']?.toString(),
    );
  }
}
