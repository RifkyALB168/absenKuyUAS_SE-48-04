import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/constants/api_config.dart';
import '../../data/models/user_model.dart';

class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

enum LoginMode { anggota, ukm }

class AuthLoginResult {
  const AuthLoginResult({
    required this.token,
    required this.user,
    this.mode = LoginMode.anggota,
  });

  final String token;
  final UserModel user;
  final LoginMode mode;
}

class AuthProfile {
  const AuthProfile({required this.user, required this.managedGroupId});

  final UserModel user;
  final int? managedGroupId;
}

class AuthRepository {
  AuthRepository({this.baseUrl = apiBaseUrl, this.client});

  final String baseUrl;
  final http.Client? client;

  // Registrasi akun baru.
  Future<UserModel> register({
    required String nama,
    required String email,
    required String password,
  }) async {
    final payload = await _postJson('/auth/register', {
      'nama': nama.trim(),
      'email': email.trim(),
      'password': password,
    }, expectedStatusCode: 201);

    if (payload['data'] is! Map) {
      throw const AuthApiException('Format respons registrasi tidak valid.');
    }

    return UserModel.fromJson(
      Map<String, dynamic>.from(payload['data'] as Map),
    );
  }

  // Login menggunakan email dan password.
  Future<AuthLoginResult> login(
    String email,
    String password, {
    LoginMode mode = LoginMode.anggota,
  }) async {
    final payload = await _postJson('/auth/login', {
      'email': email.trim(),
      'password': password,
      'loginAs': mode.name,
    }, expectedStatusCode: 200);

    final data = payload['data'];

    if (data is! Map || data['token'] is! String || data['user'] is! Map) {
      throw const AuthApiException('Format respons login tidak valid.');
    }

    return AuthLoginResult(
      token: data['token'] as String,
      user: UserModel.fromJson(Map<String, dynamic>.from(data['user'] as Map)),
      mode: data['loginAs'] == 'ukm' ? LoginMode.ukm : LoginMode.anggota,
    );
  }

  // Memvalidasi token dan mengambil profil pengguna.
  Future<AuthProfile> getProfile(String token) async {
    final payload = await _getJson(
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

    int? managedGroupId;
    final memberships = data['memberships'];
    if (data['canManage'] == true && memberships is List) {
      for (final membership in memberships) {
        if (membership is Map && membership['role'] == 'pengurus') {
          final id = int.tryParse(membership['groupId'].toString());
          if (id != null && id > 0) {
            managedGroupId = id;
            break;
          }
        }
      }
    }
    return AuthProfile(
      user: UserModel.fromJson(Map<String, dynamic>.from(data['user'] as Map)),
      managedGroupId: managedGroupId,
    );
  }

  Future<void> verifyEmail(String token) async {
    await _postJson('/auth/verify-email', {
      'token': token,
    }, expectedStatusCode: 200);
  }

  Future<void> resendVerification(String email) async {
    await _postJson('/auth/resend-verification', {
      'email': email,
    }, expectedStatusCode: 200);
  }

  // Mengirim request POST ke backend.
  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    required int expectedStatusCode,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final transport = client ?? http.Client();

    try {
      final response = await transport
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = _decode(response.body);

      if (response.statusCode == expectedStatusCode) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }

        throw const AuthApiException('Format respons server tidak valid.');
      }

      throw _failure(response.statusCode, decoded);
    } on SocketException {
      throw const AuthApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
      );
    } on TimeoutException {
      throw const AuthApiException(
        'Server tidak merespons. Silakan coba lagi.',
      );
    } on http.ClientException {
      throw const AuthApiException('Koneksi ke server terputus.');
    } finally {
      if (client == null) {
        transport.close();
      }
    }
  }

  // Mengirim request GET dengan token JWT.
  Future<Map<String, dynamic>> _getJson(
    String path, {
    required String token,
    required int expectedStatusCode,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final transport = client ?? http.Client();

    try {
      final response = await transport
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      final decoded = _decode(response.body);

      if (response.statusCode == expectedStatusCode) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }

        throw const AuthApiException('Format respons server tidak valid.');
      }

      throw _failure(response.statusCode, decoded);
    } on SocketException {
      throw const AuthApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
      );
    } on TimeoutException {
      throw const AuthApiException(
        'Server tidak merespons. Silakan coba lagi.',
      );
    } on http.ClientException {
      throw const AuthApiException('Koneksi ke server terputus.');
    } finally {
      if (client == null) {
        transport.close();
      }
    }
  }

  // Mengubah respons JSON menjadi object.
  Object? _decode(String body) {
    if (body.trim().isEmpty) return null;

    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  // Menangani pesan error dari backend.
  AuthApiException _failure(int statusCode, Object? decoded) {
    final serverMessage = decoded is Map<String, dynamic>
        ? decoded['message']?.toString()
        : null;

    return AuthApiException(
      serverMessage?.isNotEmpty == true
          ? serverMessage!
          : 'Permintaan gagal. Silakan coba lagi.',
      statusCode: statusCode,
      code: decoded is Map<String, dynamic>
          ? decoded['code']?.toString()
          : null,
    );
  }
}
