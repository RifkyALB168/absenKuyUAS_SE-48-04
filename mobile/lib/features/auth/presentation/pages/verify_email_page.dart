import 'package:flutter/material.dart';

import '../../domain/repositories/auth_repository.dart';

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({
    super.key,
    required this.email,
    required this.repository,
    required this.onVerified,
    required this.onSignOut,
  });

  final String email;
  final AuthRepository repository;
  final VoidCallback onVerified;
  final VoidCallback onSignOut;

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  final _link = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action,
    VoidCallback onSuccess,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) onSuccess();
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _verify() {
    final input = _link.text.trim();
    final uri = Uri.tryParse(input);
    final token = uri != null && uri.hasScheme
        ? uri.queryParameters['token'] ?? ''
        : input;
    if (token.trim().isEmpty) {
      setState(
        () => _error = 'Masukkan tautan atau token verifikasi dari email.',
      );
      return;
    }
    _run(() => widget.repository.verifyEmail(token), widget.onVerified);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verifikasi Email')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Verifikasi ${widget.email} untuk melanjutkan.'),
          const SizedBox(height: 16),
          TextField(
            controller: _link,
            enabled: !_busy,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Tautan atau token verifikasi',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _verify,
            child: const Text('Verifikasi'),
          ),
          TextButton(
            onPressed: _busy ? null : widget.onVerified,
            child: const Text('Saya Sudah Verifikasi'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(
                    () => widget.repository.resendVerification(widget.email),
                    () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Permintaan kirim ulang sudah diterima.'),
                      ),
                    ),
                  ),
            child: const Text('Kirim Ulang Email'),
          ),
          TextButton(
            onPressed: _busy ? null : widget.onSignOut,
            child: const Text('Keluar'),
          ),
        ],
      ),
    ),
  );
}
