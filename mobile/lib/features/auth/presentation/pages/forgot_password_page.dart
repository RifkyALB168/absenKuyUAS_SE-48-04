import 'package:flutter/material.dart';

import '../../domain/repositories/auth_repository.dart';

// Meminta tautan atur ulang kata sandi. Tautan dibuka dari email di browser.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.repository, this.initialEmail = ''});

  final AuthRepository? repository;
  final String initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late final AuthRepository _repository = widget.repository ?? AuthRepository();
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialEmail);

  String? _error;
  String? _success;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _controller.text.trim();

    if (email.isEmpty) {
      setState(() => _error = 'Email tidak boleh kosong');
      return;
    }

    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = 'Format email tidak valid');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });

    try {
      await _repository.forgotPassword(email);

      if (!mounted) return;

      setState(() {
        _success =
            'Jika email terdaftar, tautan atur ulang kata sandi sudah dikirim. Periksa kotak masuk Anda.';
      });
    } on AuthApiException catch (error) {
      if (!mounted) return;

      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Lupa kata sandi')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            Text(
              'Masukkan email akun Anda. Kami akan mengirim tautan untuk memilih kata sandi baru.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              enabled: !_busy,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: 'Email',
                hintText: 'nama@email.com',
                errorText: _error,
                prefixIcon: const Icon(Icons.email_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_success != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(_success!, style: textTheme.bodyMedium),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Kirim tautan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
