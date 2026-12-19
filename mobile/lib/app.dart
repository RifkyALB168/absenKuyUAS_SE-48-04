import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'data/database/database_helper.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/services/session_service.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/auth/presentation/pages/verify_email_page.dart';
import 'features/home/presentation/pages/main_page.dart';
import 'features/splash/presentation/pages/splash_page.dart';

class AbsenKuyApp extends StatelessWidget {
  const AbsenKuyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'absenKuy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: child!,
      ),
      home: SplashPage(
        nextPageBuilder: (_) => const InitialPageResolver(),
      ),
    );
  }
}

class InitialPageResolver extends StatefulWidget {
  const InitialPageResolver({super.key});

  @override
  State<InitialPageResolver> createState() => _InitialPageResolverState();
}

class _InitialPageResolverState extends State<InitialPageResolver> {
  late final Future<Widget> initialPage;

  @override
  void initState() {
    super.initState();
    initialPage = _getInitialPage();
  }

  // Memulihkan sesi: validasi ke server saat online, pakai data tersimpan
  // saat server tidak terjangkau, dan kembali ke Login hanya jika sesi
  // memang ditolak. Token tidak pernah ditulis ke log.
  Future<Widget> _getInitialPage() async {
    try {
      final check = await SessionService(
        storage: DatabaseHelper.instance,
        repository: AuthRepository(),
      ).restore();

      debugPrint('[SESSION] Hasil pemeriksaan: ${check.status.name}');

      if (!check.canEnter) {
        return const LoginPage();
      }

      // Akun belum terverifikasi diarahkan ke layar Verifikasi Email.
      return check.emailVerified ? const MainPage() : const VerifyEmailPage();
    } catch (error) {
      debugPrint('[SESSION] Gagal memeriksa sesi: ${error.runtimeType}');
      return const LoginPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: initialPage,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return snapshot.data ?? const LoginPage();
        }

        return const Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
