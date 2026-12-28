import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/database/database_helper.dart';
import '../../data/repositories/http_auth_repository.dart';
import '../../domain/repositories/auth_repository.dart';
import 'login_page.dart';

// Tab Profil: identitas dari sesi lokal dan tombol Keluar.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.repository});

  final AuthRepository? repository;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final Future<Map<String, dynamic>?> _session = DatabaseHelper.instance
      .getSession();

  bool _isLoggingOut = false;

  Future<void> _logout() async {
    if (_isLoggingOut) return;

    final navigator = Navigator.of(context);
    setState(() => _isLoggingOut = true);

    try {
      final session = await DatabaseHelper.instance.getSession();
      final token = session?['token']?.toString();

      if (token != null && token.isNotEmpty) {
        try {
          // Mencabut sesi di server. Jika gagal (mis. offline), pengguna
          // tetap keluar dari perangkat ini.
          await (widget.repository ?? HttpAuthRepository()).logout(token);
        } on AuthApiException {
          // Diabaikan: sesi lokal tetap dihapus di bawah.
        }
      }

      await DatabaseHelper.instance.clearSession();
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }

    if (!navigator.mounted) return;

    await navigator.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: FutureBuilder<Map<String, dynamic>?>(
        future: _session,
        builder: (context, snapshot) {
          final nama = snapshot.data?['nama']?.toString() ?? '';
          final username = snapshot.data?['username']?.toString() ?? '';

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              Text(
                'Profil',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (nama.isNotEmpty)
                Text(
                  nama,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (username.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(username, style: textTheme.bodyMedium),
              ],
              const SizedBox(height: AppSpacing.xxl),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppTheme.minTouchTarget,
                ),
                child: OutlinedButton.icon(
                  onPressed: _isLoggingOut ? null : _logout,
                  icon: _isLoggingOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.logout),
                  label: const Text('Keluar'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
