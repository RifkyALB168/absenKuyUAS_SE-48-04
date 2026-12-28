import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/identity_rules.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/services/session_service.dart';

/// Melengkapi NIM akun lama. Boleh ditunda: hak yang sudah aktif tidak dibatasi.
class CompleteNimPage extends StatefulWidget {
  const CompleteNimPage({
    super.key,
    required this.repository,
    required this.storage,
    required this.onCompleted,
    required this.onPostponed,
    required this.onSessionRejected,
  });

  final AuthRepository repository;
  final SessionStorage storage;
  final VoidCallback onCompleted;
  final VoidCallback onPostponed;
  final VoidCallback onSessionRejected;

  @override
  State<CompleteNimPage> createState() => _CompleteNimPageState();
}

class _CompleteNimPageState extends State<CompleteNimPage> {
  final _nim = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nim.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nim = _nim.text.trim();
    if (!nimPattern.hasMatch(nim)) {
      setState(() => _error = 'NIM harus 3-30 karakter tanpa spasi');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final session = await widget.storage.getSession();
      await widget.repository.completeNim(
        session?['token']?.toString() ?? '',
        nim,
      );
      if (mounted) widget.onCompleted();
    } on AuthApiException catch (error) {
      if (!mounted) return;
      if (error.isSessionRejected) {
        widget.onSessionRejected();
        return;
      }
      setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Terjadi kesalahan. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text('Lengkapi NIM'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          const Text(
            'Akun Anda belum memiliki NIM. NIM membantu Pengurus UKM mengenali '
            'anggotanya dan tidak dapat diubah setelah disimpan.',
          ),
          const SizedBox(height: AppSpacing.xl),
          TextField(
            controller: _nim,
            enabled: !_busy,
            autocorrect: false,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'NIM',
              errorText: _error,
              errorMaxLines: 3,
              prefixIcon: const Icon(Icons.badge_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTarget,
            ),
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Menyimpan...' : 'Simpan NIM'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: _busy ? null : widget.onPostponed,
            child: const Text('Nanti saja'),
          ),
        ],
      ),
    ),
  );
}
