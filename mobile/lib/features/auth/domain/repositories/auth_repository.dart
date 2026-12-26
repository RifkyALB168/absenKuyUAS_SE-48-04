import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../../core/constants/api_config.dart';
import '../../data/models/user_model.dart';

class AuthApiException implements Exception {
  const AuthApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;

  // Kode error stabil dari backend, mis. NOT_PENGURUS atau SESSION_INVALID.
  final String? code;

  // True jika permintaan gagal sebelum ada jawaban server (jaringan putus,
  // timeout). Berbeda dari sesi yang ditolak server.
  final bool isNetworkError;

  // Hanya penolakan eksplisit dari server yang mengakhiri sesi. Kata sandi
  // salah juga berstatus 401, tetapi sesinya masih sah.
  bool get isSessionRejected {
    if (isNetworkError) return false;
    if (statusCode == 401) return code != 'INVALID_CREDENTIALS';
    return statusCode == 403 && code == 'ACCOUNT_INACTIVE';
  }

  @override
  String toString() => message;
}

class AuthLoginResult {
  const AuthLoginResult({
    required this.token,
    required this.user,
    required this.loginAs,
    this.expiresAt,
    this.memberships = const [],
  });

  final String token;
  final String? expiresAt;
  final UserModel user;
  final LoginMode loginAs;
  final List<MembershipModel> memberships;
}

class AuthRegistration {
  const AuthRegistration({required this.user, required this.recoveryCode});

  final UserModel user;

  // Hanya dikirim sekali oleh server. Jangan disimpan atau dicatat di log.
  final String recoveryCode;
}

class AuthRefreshResult {
  const AuthRefreshResult({required this.token, this.expiresAt});

  final String token;
  final String? expiresAt;
}

class AuthRepository {
  AuthRepository({
    this.baseUrl = apiBaseUrl,
    this.client,
  });

  final String baseUrl;
  final http.Client? client;

  // Registrasi akun baru. Server hanya membuat akun Anggota.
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

  // Login menggunakan username dan password. Mode UKM hanya berhasil untuk
  // akun dengan hak Pengurus aktif.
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
    );
  }

  // Memvalidasi token dan mengambil profil beserta hak per UKM.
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
      needsRecoveryCode: data['needsRecoveryCode'] == true,
    );
  }

  // Dipertahankan untuk pemanggil lama (mis. pemulihan sesi di app.dart).
  Future<UserModel> getCurrentUser(String token) async {
    return (await getProfile(token)).user;
  }

  // Melengkapi NIM akun lama. NIM yang sudah terisi tidak dapat diubah.
  Future<UserModel> completeNim(String token, String nim) async {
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

  // Mengganti kata sandi dengan kode pemulihan sekali pakai. Server mencabut
  // semua sesi akun, jadi pengguna perlu masuk lagi.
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

  // Membuat kode pemulihan baru; kode lama langsung hangus.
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

  // Menukar token yang masih sah dengan token baru; token lama dicabut.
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

  // Mencabut sesi di server. Pemanggil tetap menghapus sesi lokal.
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
