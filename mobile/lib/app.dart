import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'data/database/database_helper.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/pages/login_page.dart';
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

  // Memeriksa sesi lokal dan memvalidasi token ke backend.
  Future<Widget> _getInitialPage() async {
    try {
      debugPrint('[SESSION] Memeriksa sesi SQLite...');

      final session = await DatabaseHelper.instance.getSession();

      if (session == null) {
        debugPrint('[SESSION] Tidak ada sesi tersimpan.');
        return const LoginPage();
      }

      final token = session['token']?.toString();

      debugPrint('[SESSION] Sesi ditemukan.');
      debugPrint('[SESSION] Token tersedia: ${token?.isNotEmpty == true}');

      if (token == null || token.isEmpty) {
        debugPrint('[SESSION] Token kosong. Menghapus sesi.');
        await DatabaseHelper.instance.clearSession();
        return const LoginPage();
      }

      try {
        debugPrint('[SESSION] Memvalidasi token ke backend...');

        await AuthRepository().getCurrentUser(token);

        debugPrint('[SESSION] Token valid. Membuka MainPage.');
        return const MainPage();
      } on AuthApiException catch (error) {
        debugPrint('[SESSION] Validasi gagal.');
        debugPrint('[SESSION] HTTP status: ${error.statusCode}');
        debugPrint('[SESSION] Pesan: ${error.message}');

        if (error.statusCode == 401) {
          debugPrint('[SESSION] Token tidak valid. Menghapus sesi.');
          await DatabaseHelper.instance.clearSession();
        }

        return const LoginPage();
      }
    } catch (error, stackTrace) {
      debugPrint('[SESSION] Terjadi error saat memeriksa sesi.');
      debugPrint('[SESSION] Error: $error');
      debugPrintStack(stackTrace: stackTrace);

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
