import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/repositories/http_auth_repository.dart';
import '../../domain/identity_rules.dart';
import '../../domain/repositories/auth_repository.dart';
import 'save_recovery_code_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.repository});

  final AuthRepository? repository;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final namaController = TextEditingController();
  final usernameController = TextEditingController();
  final nimController = TextEditingController();
  final passwordController = TextEditingController();

  late final AuthRepository authRepository =
      widget.repository ?? HttpAuthRepository();

  bool isPasswordVisible = false;
  bool isLoading = false;

  @override
  void dispose() {
    namaController.dispose();
    usernameController.dispose();
    nimController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> handleRegister() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final nama = namaController.text.trim();
    final username = usernameController.text.trim();
    final nim = nimController.text.trim();
    final password = passwordController.text;

    // Validasi nama.
    if (nama.isEmpty || nama.length > 100) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Nama lengkap wajib diisi, maksimal 100 karakter!'),
        ),
      );
      return;
    }

    // Validasi username.
    if (!usernamePattern.hasMatch(username)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Username harus 3-50 karakter tanpa spasi!'),
        ),
      );
      return;
    }

    // Validasi NIM.
    if (!nimPattern.hasMatch(nim)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('NIM harus 3-30 karakter tanpa spasi!')),
      );
      return;
    }

    // Validasi password.
    if (password.length < minPasswordLength) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password minimal $minPasswordLength karakter!'),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final registration = await authRepository.register(
        nama: nama,
        username: username,
        nim: nim,
        password: password,
      );

      if (!mounted) return;

      // Kode hanya tampil sekali, jadi layar ini harus dikonfirmasi dulu
      // sebelum kembali ke Login.
      await navigator.pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (pageContext) => SaveRecoveryCodePage(
            code: registration.recoveryCode,
            doneLabel: 'Lanjutkan ke Login',
            onDone: () {
              Navigator.of(pageContext).pop();
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Registrasi berhasil! Silakan login.'),
                ),
              );
            },
          ),
        ),
      );
    } on AuthApiException catch (error) {
      if (!mounted) return;

      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;

      messenger.showSnackBar(
        const SnackBar(content: Text('Terjadi kesalahan. Silakan coba lagi.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.xl),

              // Tombol kembali.
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
              ),

              const SizedBox(height: AppSpacing.xl),

              // Logo.
              Center(child: Image.asset('assets/images/logo.webp', height: 80)),

              const SizedBox(height: AppSpacing.xxl),

              const Text(
                'Buat Akun Baru',
                style: TextStyle(
                  fontSize: AppTypography.headlineSize,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(height: AppSpacing.sm),

              const Text(
                'Daftarkan akunmu untuk mulai menggunakan absenKuy.',
                style: TextStyle(
                  fontSize: AppTypography.bodySize,
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: AppSpacing.xxl),

              const Text(
                'Nama Lengkap',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              const SizedBox(height: AppSpacing.sm),

              TextField(
                controller: namaController,
                decoration: const InputDecoration(
                  hintText: 'Masukkan nama lengkap',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              const Text(
                'Username',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              const SizedBox(height: AppSpacing.sm),

              TextField(
                controller: usernameController,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  hintText: 'Masukkan username',
                  helperText: 'Huruf, angka, titik, garis bawah, atau tanda hubung. Dipakai untuk masuk.',
                  helperMaxLines: 2,
                  prefixIcon: Icon(Icons.alternate_email),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              const Text('NIM', style: TextStyle(fontWeight: FontWeight.w600)),

              const SizedBox(height: AppSpacing.sm),

              TextField(
                controller: nimController,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  hintText: 'Masukkan NIM',
                  helperText: 'Identitas mahasiswa untuk Pengurus UKM, bukan untuk reset sandi.',
                  helperMaxLines: 2,
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              const Text(
                'Password',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              const SizedBox(height: AppSpacing.sm),

              TextField(
                controller: passwordController,
                obscureText: !isPasswordVisible,
                decoration: InputDecoration(
                  hintText: 'Masukkan password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(() {
                        isPasswordVisible = !isPasswordVisible;
                      });
                    },
                    icon: Icon(
                      isPasswordVisible
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.xxl),

              // Tombol daftar.
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 48,
                ),
                child: ElevatedButton(
                  onPressed: isLoading ? null : handleRegister,
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Daftar',
                          style: TextStyle(
                            fontSize: AppTypography.bodySize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Sudah punya akun? Masuk'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
