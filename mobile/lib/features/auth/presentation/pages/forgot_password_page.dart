import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/repositories/http_auth_repository.dart';
import '../../domain/identity_rules.dart';
import '../../domain/repositories/auth_repository.dart';

/// Mengatur ulang kata sandi dengan username dan kode pemulihan pribadi.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.repository});

  final AuthRepository? repository;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  late final AuthRepository _repository =
      widget.repository ?? HttpAuthRepository();

  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  bool _busy = false;
  bool _isPasswordVisible = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _code.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await _repository.resetPassword(
        username: _username.text,
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) return;

      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi berhasil diubah. Masuk dengan kata sandi baru, lalu '
            'buat kode pemulihan pengganti.',
          ),
        ),
      );
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Terjadi kesalahan. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String? Function(String value) validate,
    String? hint,
    String? helper,
    bool isPassword = false,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: TextFormField(
        controller: controller,
        enabled: !_busy,
        autocorrect: false,
        enableSuggestions: false,
        obscureText: isPassword && !_isPasswordVisible,
        textCapitalization: capitalization,
        validator: (value) => validate(value ?? ''),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
          helperMaxLines: 2,
          errorMaxLines: 2,
          prefixIcon: Icon(icon),
          border: const OutlineInputBorder(),
          suffixIcon: isPassword
              ? IconButton(
                  tooltip: _isPasswordVisible
                      ? 'Sembunyikan kata sandi'
                      : 'Tampilkan kata sandi',
                  onPressed: () =>
                      setState(() => _isPasswordVisible = !_isPasswordVisible),
                  icon: Icon(
                    _isPasswordVisible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Atur Ulang Kata Sandi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Reset dengan Kode Pemulihan',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppTypography.titleSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Masukkan username, kode pemulihan pribadi Anda, dan kata '
                  'sandi baru. Seluruh sesi perangkat lama akan otomatis '
                  'keluar.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xl),
                _field(
                  controller: _username,
                  label: 'Username',
                  icon: Icons.alternate_email,
                  validate: (value) => value.trim().isEmpty
                      ? 'Username tidak boleh kosong'
                      : null,
                ),
                _field(
                  controller: _code,
                  label: 'Kode Pemulihan Akun Pribadi',
                  hint: 'XXXX-XXXX-XXXX-XXXX',
                  helper:
                      'Kode pribadi sekali pakai milik Anda, bukan Kode UKM.',
                  icon: Icons.key_outlined,
                  capitalization: TextCapitalization.characters,
                  validate: (value) => value.trim().isEmpty
                      ? 'Kode pemulihan tidak boleh kosong'
                      : null,
                ),
                _field(
                  controller: _password,
                  label: 'Kata Sandi Baru',
                  helper: 'Minimal $minPasswordLength karakter.',
                  icon: Icons.lock_outline,
                  isPassword: true,
                  validate: (value) => value.length < minPasswordLength
                      ? 'Kata sandi minimal $minPasswordLength karakter'
                      : null,
                ),
                _field(
                  controller: _confirmation,
                  label: 'Konfirmasi Kata Sandi Baru',
                  icon: Icons.lock_outline,
                  isPassword: true,
                  validate: (value) => value != _password.text
                      ? 'Konfirmasi kata sandi tidak sama'
                      : null,
                ),
                if (_error != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.errorTint,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.errorBorder),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppColors.errorText),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppTheme.minTouchTarget,
                  ),
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(
                      _busy ? 'Menyimpan...' : 'Simpan Kata Sandi Baru',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const Text(
                  'Kode pemulihan juga hilang? Hubungi Admin absenKuy dan '
                  'siapkan KTM serta informasi keanggotaan UKM Anda. Admin '
                  'tidak akan meminta kata sandi Anda.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppTypography.bodySize,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
