import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/database/database_helper.dart';
import '../../../home/presentation/pages/main_page.dart';
import '../../domain/repositories/auth_repository.dart';
import 'login_page.dart';

// Ditampilkan untuk akun yang emailnya belum terverifikasi.
class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key, this.repository});

  final AuthRepository? repository;

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  static const _cooldownSeconds = 60;

  late final AuthRepository _repository = widget.repository ?? AuthRepository();

  String _email = '';
  String? _token;
  String? _message;
  bool _isError = false;
  bool _busy = false;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final session = await DatabaseHelper.instance.getSession();

    if (!mounted) return;

    setState(() {
      _email = session?['email']?.toString() ?? '';
      _token = session?['token']?.toString();
    });
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _cooldownSeconds);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;

      if (_cooldown <= 1) {
        timer.cancel();
      }

      setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
    });
  }

  void _show(String message, {bool error = false}) {
    setState(() {
      _message = message;
      _isError = error;
    });
  }

  Future<void> _resend() async {
    if (_busy || _cooldown > 0 || _email.isEmpty) return;

    setState(() => _busy = true);

    try {
      await _repository.resendVerification(_email);
      _show('Email verifikasi dikirim ke $_email. Periksa kotak masuk Anda.');
      _startCooldown();
    } on AuthApiException catch (error) {
      _show(error.message, error: true);

      if (error.code == 'RATE_LIMITED') _startCooldown();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkVerified() async {
    final token = _token;

    if (_busy || token == null || token.isEmpty) return;

    setState(() => _busy = true);

    final navigator = Navigator.of(context);

    try {
      final profile = await _repository.getProfile(token);

      if (!profile.user.emailVerified) {
        _show('Email belum terverifikasi. Buka tautan di email Anda dulu.',
            error: true);
        return;
      }

      if (!navigator.mounted) return;

      await navigator.pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(builder: (_) => const MainPage()),
        (_) => false,
      );
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await _backToLogin();
        return;
      }

      _show(error.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backToLogin() async {
    final navigator = Navigator.of(context);
    final token = _token;

    if (token != null && token.isNotEmpty) {
      try {
        await _repository.logout(token);
      } on AuthApiException {
        // Sesi lokal tetap dihapus.
      }
    }

    await DatabaseHelper.instance.clearSession();

    if (!navigator.mounted) return;

    await navigator.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            const SizedBox(height: 24),
            Icon(Icons.mark_email_unread_outlined,
                size: 64, color: colorScheme.primary),
            const SizedBox(height: 20),
            Text(
              'Verifikasi email Anda',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              _email.isEmpty
                  ? 'Kami mengirim tautan verifikasi ke email Anda.'
                  : 'Kami mengirim tautan verifikasi ke $_email. Buka email itu dan tekan tautannya.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            if (_message != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: _isError ? colorScheme.error : null,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _checkVerified,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Saya sudah verifikasi'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: (_busy || _cooldown > 0) ? null : _resend,
                child: Text(
                  _cooldown > 0
                      ? 'Kirim ulang email ($_cooldown dtk)'
                      : 'Kirim ulang email',
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? null : _backToLogin,
              child: const Text('Keluar'),
            ),
          ],
        ),
      ),
    );
  }
}
