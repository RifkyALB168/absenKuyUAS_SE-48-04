import 'package:flutter/material.dart';

import '../../../../core/constants/api_config.dart';
import '../../../../core/error/error.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/database/database_helper.dart';
import '../../../attendance/data/datasources/attendance_api.dart';
import '../../../event/presentation/pages/event_list_page.dart';
import '../../../group/presentation/pages/manage_group_page.dart';
import '../../../home/presentation/pages/main_page.dart';
import '../../../notification/notifying_attendance_repository.dart';
import '../../../notification/reminder_sync.dart';
import '../../data/repositories/http_auth_repository.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/services/session_service.dart';
import 'complete_nim_page.dart';
import 'login_page.dart';
import 'renew_recovery_code_page.dart';

/// Menentukan tujuan setelah login dan saat memulihkan sesi dari Splash.
class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    this.repository,
    this.storage,
    this.baseUrl = apiBaseUrl,
  });

  final AuthRepository? repository;
  final SessionStorage? storage;

  /// Alamat API presensi untuk halaman tujuan.
  final String baseUrl;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  late final _repository = widget.repository ?? HttpAuthRepository();
  late final _storage = widget.storage ?? DatabaseHelper.instance;
  late final _sessions = SessionService(
    storage: _storage,
    repository: _repository,
  );
  late Future<Widget> _destination;
  bool _leaving = false;

  // Pengguna memilih melengkapi NIM nanti; ditanyakan lagi saat aplikasi dibuka.
  bool _nimPostponed = false;
  bool _recoveryCodePostponed = false;

  @override
  void initState() {
    super.initState();
    _destination = _resolve();
  }

  void _refresh() {
    final destination = _resolve();
    setState(() {
      _destination = destination;
    });
  }

  Future<Widget> _resolve() async {
    final check = await _sessions.restore();
    if (check.status == SessionStatus.none) {
      await _storage.clearSession();
      return const LoginPage();
    }
    if (check.status == SessionStatus.invalid) {
      final error = check.error;
      if (error?.code == 'ACCOUNT_INACTIVE' ||
          error?.code == 'LOGIN_MODE_MISMATCH' ||
          error?.code == 'NOT_PENGURUS') {
        return Scaffold(
          body: AppErrorView.accessDenied(
            message: error!.message,
            actionLabel: 'Masuk Ulang',
            onAction: _refresh,
          ),
        );
      }
      return Scaffold(
        body: AppErrorView.sessionExpired(
          message: error?.message ?? 'Sesi berakhir. Silakan masuk kembali.',
          onReauthenticate: _refresh,
        ),
      );
    }

    final profile = check.profile;
    if (profile == null) throw check.error!;

    if (profile.user.nim == null && !_nimPostponed) {
      return CompleteNimPage(
        repository: _repository,
        storage: _storage,
        onCompleted: _refresh,
        onPostponed: () {
          _nimPostponed = true;
          _refresh();
        },
        onSessionRejected: _refresh,
      );
    }

    if (profile.needsRecoveryCode && !_recoveryCodePostponed) {
      return RenewRecoveryCodePage(
        repository: _repository,
        storage: _storage,
        isFirstCode: true,
        onDone: _refresh,
        onPostponed: () {
          _recoveryCodePostponed = true;
          _refresh();
        },
        onSessionRejected: _refresh,
      );
    }

    final baseUrl = Uri.tryParse(widget.baseUrl);
    final attendance = baseUrl != null && AttendanceApi.supports(baseUrl)
        ? AttendanceApi(
            baseUrl: baseUrl,
            accessToken: () async =>
                (await _storage.getSession())?['token'] as String?,
            onSessionRejected: _clearRejectedSession,
          )
        : null;

    if (check.loginMode != LoginMode.ukm) {
      return MainPage(attendanceRepository: attendance);
    }

    final managedGroupId = profile.memberships
        .where((membership) => membership.isPengurus)
        .firstOrNull
        ?.groupId;
    if (managedGroupId == null) {
      return Scaffold(
        body: AppErrorView.accessDenied(
          message: 'Akses Pengurus sudah tidak aktif. Masuk kembali sebagai Anggota.',
          actionLabel: 'Masuk Ulang',
          onAction: () => _returnToLogin(revoke: true),
        ),
      );
    }

    final notifyingAttendance = attendance == null
        ? null
        : NotifyingAttendanceRepository(
            attendance,
            ReminderSync.instance.gateway,
          );

    return ManageGroupPage(
      initialGroupId: managedGroupId,
      reminders: ReminderSync.instance,
      onReauthenticate: _returnToLogin,
      onSignOut: () => _returnToLogin(revoke: true),
      onOpenEvents: (group) => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => EventListPage(
            group: group,
            attendanceRepository: notifyingAttendance,
            showBackButton: true,
            onReauthenticate: _returnToLogin,
          ),
        ),
      ),
    );
  }

  Future<void> _clearRejectedSession(String token) async {
    final storage = _storage;
    if (storage is DatabaseHelper) {
      await storage.clearRejectedSession(token);
    } else if ((await storage.getSession())?['token'] == token) {
      await storage.clearSession();
    }
  }

  Future<void> _returnToLogin({bool revoke = false}) async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (revoke) {
        await _sessions.logout();
      } else {
        await _storage.clearSession();
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menghapus sesi. Silakan coba lagi.'),
        ),
      );
    } finally {
      _leaving = false;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: _destination,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(
          body: AppLoadingView(message: 'Memeriksa sesi...'),
        );
      }
      if (snapshot.data case final destination?) return destination;
      final error = snapshot.error;
      return Scaffold(
        body: AppErrorView(
          failure: AppFailure(
            code: AppErrorCode.unknown,
            title: 'Sesi belum dapat diperiksa',
            message: error is AuthApiException
                ? error.message
                : 'Silakan coba lagi untuk memeriksa sesi Anda.',
          ),
          onRetry: _refresh,
        ),
      );
    },
  );
}
