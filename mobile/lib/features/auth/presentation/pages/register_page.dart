
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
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
    if (nama.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Nama lengkap wajib diisi!'),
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
        const SnackBar(
          content: Text('NIM harus 3-30 karakter tanpa spasi!'),
        ),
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

      messenger.showSnackBar(
        SnackBar(
          content: Text(error.message),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Terjadi kesalahan. Silakan coba lagi.',
          ),
        ),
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
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),

              // Tombol kembali.
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
              ),

              const SizedBox(height: 24),

              // Logo.
              Center(
                child: Image.asset(
                  'assets/images/logo.webp',
                  height: 80,
                ),
              ),

              const SizedBox(height: 32),

              const Text(
                'Buat Akun Baru',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Daftarkan akunmu untuk mulai menggunakan absenKuy.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 32),

              const Text(
                'Nama Lengkap',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

              TextField(
                controller: namaController,
                decoration: const InputDecoration(
                  hintText: 'Masukkan nama lengkap',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Username',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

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

              const SizedBox(height: 20),

              const Text(
                'NIM',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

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

              const SizedBox(height: 20),

              const Text(
                'Password',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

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

              const SizedBox(height: 32),

              // Tombol daftar.
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: isLoading ? null : handleRegister,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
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
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 24),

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
