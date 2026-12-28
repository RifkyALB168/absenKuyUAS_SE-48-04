import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/services/session_service.dart';
import '../widgets/recovery_code_card.dart';
import 'save_recovery_code_page.dart';

/// Membuat kode pemulihan baru dari sesi aktif dengan pembuktian kata sandi.
///
/// Dipakai dari Profil, dan setelah login bila akun belum punya kode
/// ([isFirstCode]): akun lama atau akun yang baru mereset kata sandi.
class RenewRecoveryCodePage extends StatefulWidget {
  const RenewRecoveryCodePage({
    super.key,
    required this.repository,
    required this.storage,
    required this.onDone,
    required this.onSessionRejected,
    this.onPostponed,
    this.isFirstCode = false,
  });

  final AuthRepository repository;
  final SessionStorage storage;
  final VoidCallback onDone;
  final VoidCallback onSessionRejected;
  final VoidCallback? onPostponed;
  final bool isFirstCode;

  @override
  State<RenewRecoveryCodePage> createState() => _RenewRecoveryCodePageState();
}

class _RenewRecoveryCodePageState extends State<RenewRecoveryCodePage> {
  final _password = TextEditingController();
  bool _busy = false;
  bool _isPasswordVisible = false;
  String? _error;
  String? _code;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Kata sandi wajib diisi');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final session = await widget.storage.getSession();
      final code = await widget.repository.createRecoveryCode(
        session?['token']?.toString() ?? '',
        _password.text,
      );
      if (!mounted) return;
      _password.clear();
      setState(() => _code = code);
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
  Widget build(BuildContext context) {
    if (_code case final code?) {
      return SaveRecoveryCodePage(code: code, onDone: widget.onDone);
    }

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            widget.isFirstCode ? 'Buat Kode Pemulihan' : 'Ganti Kode Pemulihan',
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (widget.isFirstCode)
                const RecoveryNotice(
                  title: 'Akun Anda Belum Punya Kode Pemulihan',
                  message:
                      'Tanpa kode ini, Anda perlu bantuan Admin jika lupa kata '
                      'sandi. Kode ini bukan Kode UKM.',
                )
              else
                const RecoveryNotice(
                  title: 'Kode Lama Akan Langsung Hangus',
                  message:
                      'Membuat kode pemulihan baru akan menonaktifkan kode '
                      'sebelumnya secara permanen. Kode ini khusus untuk reset '
                      'kata sandi akun Anda, bukan Kode UKM.',
                ),
              const SizedBox(height: AppSpacing.xl),
              TextField(
                controller: _password,
                enabled: !_busy,
                obscureText: !_isPasswordVisible,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Saat Ini',
                  helperText: 'Diperlukan untuk memastikan Anda pemilik akun.',
                  errorText: _error,
                  errorMaxLines: 3,
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _isPasswordVisible
                        ? 'Sembunyikan kata sandi'
                        : 'Tampilkan kata sandi',
                    onPressed: () => setState(
                      () => _isPasswordVisible = !_isPasswordVisible,
                    ),
                    icon: Icon(
                      _isPasswordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppTheme.minTouchTarget,
                ),
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Memproses...' : 'Buat Kode Pemulihan'),
                ),
              ),
              if (widget.onPostponed != null) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: _busy ? null : widget.onPostponed,
                  child: const Text('Nanti saja'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
