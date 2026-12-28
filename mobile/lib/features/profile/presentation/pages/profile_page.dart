import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/database/database_helper.dart';
import '../../../auth/data/repositories/http_auth_repository.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../auth/presentation/pages/renew_recovery_code_page.dart';
import '../../data/datasources/profile_remote_datasource.dart';
import '../../domain/repositories/profile_repository.dart';
import 'privacy_deletion_page.dart';

/// Halaman tab Profil: ringkasan akun, Privasi & Data (DAN-05), dan keluar.
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    this.repository = const ProfileRemoteDataSource(),
    this.onReauthenticate,
    this.sessionLoader,
  });

  final ProfileRepository repository;
  final VoidCallback? onReauthenticate;
  final Future<Map<String, dynamic>?> Function()? sessionLoader;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _name = 'Anggota absenKuy';
  String _username = '-';
  String? _nim;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final session =
          await (widget.sessionLoader ?? DatabaseHelper.instance.getSession)();
      if (!mounted || session == null) return;
      final nama = session['nama']?.toString().trim();
      final username = session['username']?.toString().trim();
      final nim = session['nim']?.toString().trim();
      setState(() {
        if (nama != null && nama.isNotEmpty) _name = nama;
        if (username != null && username.isNotEmpty) _username = username;
        if (nim != null && nim.isNotEmpty) _nim = nim;
      });
    } catch (_) {
      // Abaikan jika penyimpanan sesi belum tersedia (mis. saat widget test).
    }
  }

  void _openPrivacyDeletion() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PrivacyDeletionPage(
          repository: widget.repository,
          onReauthenticate: widget.onReauthenticate,
        ),
      ),
    );
  }

  void _openRecoveryCode() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (pageContext) => RenewRecoveryCodePage(
          repository: HttpAuthRepository(),
          storage: DatabaseHelper.instance,
          onDone: () => Navigator.of(pageContext).pop(),
          onSessionRejected: _returnToLogin,
        ),
      ),
    );
  }

  void _showPrivacyPolicyDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kebijakan Privasi'),
        content: const Text(
          'absenKuy mengumpulkan foto selfie dan koordinat lokasi hanya saat '
          'Anda melakukan presensi kegiatan UKM. Bukti hanya diakses pemilik '
          'dan pengurus UKM terkait, serta dihapus otomatis setelah masa '
          'retensi berakhir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    if (_isLoggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda perlu masuk kembali untuk mengakses kegiatan dan riwayat '
          'presensi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.errorText,
              foregroundColor: AppColors.surface,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    try {
      await widget.repository.logout();
    } catch (_) {
      // Tetap lanjutkan pembersihan sesi lokal agar pengguna tidak terjebak.
    }
    if (!mounted) return;
    await _returnToLogin();
  }

  Future<void> _returnToLogin() async {
    if (widget.onReauthenticate != null) {
      widget.onReauthenticate!();
      return;
    }

    final navigator = Navigator.of(context);
    await DatabaseHelper.instance.clearSession();
    if (!navigator.mounted) return;
    await navigator.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        centerTitle: true,
        title: const Text(
          'Profil',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: AppTypography.titleSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAccountCard(),
              const SizedBox(height: AppSpacing.xl),
              _buildSectionLabel('KEAMANAN AKUN'),
              _buildSecuritySection(),
              const SizedBox(height: AppSpacing.xl),
              _buildSectionLabel('PRIVASI & DATA'),
              _buildPrivacySection(),
              const SizedBox(height: AppSpacing.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppTheme.minTouchTarget,
                ),
                child: OutlinedButton.icon(
                  onPressed: _isLoggingOut ? null : _confirmLogout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.errorText,
                    side: const BorderSide(color: AppColors.errorBorder),
                    backgroundColor: AppColors.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.controlRadius,
                      ),
                    ),
                  ),
                  icon: _isLoggingOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.errorText,
                          ),
                        )
                      : const Icon(Icons.logout_rounded, size: 20),
                  label: Text(
                    _isLoggingOut ? 'Keluar...' : 'Keluar dari Akun',
                    style: const TextStyle(
                      fontSize: AppTypography.bodySize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.primaryTint,
              child: Icon(
                Icons.person_rounded,
                size: 28,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppTypography.sectionSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _nim == null ? '@$_username' : '@$_username · NIM $_nim',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppTypography.bodySize,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
    child: Text(
      label,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: AppTypography.captionSize,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    ),
  );

  Widget _buildSecuritySection() {
    return Material(
      clipBehavior: Clip.antiAlias,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.key_outlined,
            color: AppColors.primary,
            size: 20,
          ),
        ),
        title: const Text(
          'Kode Pemulihan Pribadi',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: AppTypography.bodySize,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: const Text(
          'Buat kode baru (kode lama otomatis nonaktif)',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: AppTypography.captionSize,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.textSecondary,
        ),
        onTap: _openRecoveryCode,
      ),
    );
  }

  Widget _buildPrivacySection() {
    return Material(
      clipBehavior: Clip.antiAlias,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              title: const Text(
                'Privasi & Penghapusan Akun',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Retensi data & ajukan penghapusan akun',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppTypography.captionSize,
                ),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
              onTap: _openPrivacyDeletion,
            ),
            const Divider(height: 1, thickness: 1, color: AppColors.border),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
              ),
              title: const Text(
                'Kebijakan Privasi',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Penggunaan foto selfie & koordinat lokasi',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppTypography.captionSize,
                ),
              ),
              trailing: const Icon(
                Icons.open_in_new_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
              onTap: _showPrivacyPolicyDialog,
            ),
          ],
        ),
      ),
    );
  }
}
