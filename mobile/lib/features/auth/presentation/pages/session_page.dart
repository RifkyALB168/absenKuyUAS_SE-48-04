import 'package:flutter/material.dart';

import '../../../../core/error/error.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/database/database_helper.dart';
import '../../../attendance/data/datasources/attendance_api.dart';
import '../../../event/presentation/pages/event_list_page.dart';
import '../../../group/presentation/pages/manage_group_page.dart';
import '../../../home/presentation/pages/main_page.dart';
import '../../../notification/notifying_attendance_repository.dart';
import '../../../notification/reminder_sync.dart';
import '../../../profile/data/datasources/profile_remote_datasource.dart';
import '../../domain/repositories/auth_repository.dart';
import 'login_page.dart';
import 'verify_email_page.dart';

/// Menentukan tujuan setelah login dan saat memulihkan sesi dari Splash.
class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    this.repository,
    this.loadSession,
    this.clearSession,
  });

  final AuthRepository? repository;
  final Future<Map<String, dynamic>?> Function()? loadSession;
  final Future<void> Function()? clearSession;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  late final _repository = widget.repository ?? AuthRepository();
  late Future<Widget> _destination;
  bool _leaving = false;

  Future<void> _clearSession() =>
      (widget.clearSession ?? DatabaseHelper.instance.clearSession)();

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
    final loadSession =
        widget.loadSession ?? DatabaseHelper.instance.getSession;
    final session = await loadSession();
    if (session == null) return const LoginPage();

    final token = session['token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      await _clearSession();
      return const LoginPage();
    }

    final AuthProfile profile;
    try {
      profile = await _repository.getProfile(token);
    } on AuthApiException catch (error) {
      if (error.code == 'ACCOUNT_INACTIVE') {
        await _clearSession();
        return Scaffold(
          body: AppErrorView.accessDenied(
            message: error.message,
            actionLabel: 'Masuk Ulang',
            onAction: _refresh,
          ),
        );
      }
      if (error.statusCode == 401) {
        await _clearSession();
        return Scaffold(
          body: AppErrorView.sessionExpired(
            message: error.message,
            onReauthenticate: _refresh,
          ),
        );
      }
      rethrow;
    }

    if (!profile.user.emailVerified) {
      return VerifyEmailPage(
        email: profile.user.email,
        repository: _repository,
        onVerified: _refresh,
        onSignOut: () => _returnToLogin(revoke: true),
      );
    }

    final baseUrl = Uri.tryParse(_repository.baseUrl);
    final attendance = baseUrl != null && AttendanceApi.supports(baseUrl)
        ? AttendanceApi(baseUrl: baseUrl, accessToken: () async => token)
        : null;

    if (session['login_mode'] != LoginMode.ukm.name) {
      return MainPage(attendanceRepository: attendance);
    }

    final managedGroupId = profile.managedGroupId;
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

  Future<void> _returnToLogin({bool revoke = false}) async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (revoke) {
        try {
          await const ProfileRemoteDataSource().logout();
        } catch (_) {
          // Keluar di perangkat tetap bisa dilakukan saat server tidak terhubung.
        }
      }
      await _clearSession();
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
