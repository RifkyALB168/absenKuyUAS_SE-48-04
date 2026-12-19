import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/datasources/profile_remote_datasource.dart';
import '../../domain/repositories/profile_repository.dart';
import '../bloc/account_deletion_cubit.dart';
import '../bloc/account_deletion_state.dart';

/// Layar Privasi & Penghapusan Akun (DAN-05).
class PrivacyDeletionPage extends StatelessWidget {
  const PrivacyDeletionPage({
    super.key,
    this.repository,
    this.onReauthenticate,
    this.onOpenPrivacyPolicy,
  });

  final ProfileRepository? repository;
  final VoidCallback? onReauthenticate;
  final VoidCallback? onOpenPrivacyPolicy;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AccountDeletionCubit>(
      create: (_) =>
          AccountDeletionCubit(repository ?? const ProfileRemoteDataSource()),
      child: _PrivacyDeletionView(
        onOpenPrivacyPolicy: onOpenPrivacyPolicy,
      ),
    );
  }
}

class _PrivacyDeletionView extends StatelessWidget {
  const _PrivacyDeletionView({this.onOpenPrivacyPolicy});

  final VoidCallback? onOpenPrivacyPolicy;

  static const _impacts = [
    (
      Icons.person_off_outlined,
      '1. Profil dan akses ke seluruh UKM akan dicabut permanen',
    ),
    (
      Icons.no_photography_outlined,
      '2. Riwayat presensi dan bukti foto pribadi akan dihapus',
    ),
    (
      Icons.fact_check_outlined,
      '3. Data audit kepengurusan tertentu tetap disimpan sesuai ketentuan organisasi',
    ),
  ];

  void _showPrivacyInfoDialog(BuildContext context) {
    if (onOpenPrivacyPolicy != null) {
      onOpenPrivacyPolicy!();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kebijakan Privasi & Dukungan'),
        content: const Text(
          'Kebijakan privasi publik dan formulir penghapusan akun tersedia di '
          'halaman resmi absenKuy. Hubungi dukungan tim UKM bila membutuhkan bantuan.',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: const BackButton(color: AppColors.textPrimary),
        titleSpacing: 0,
        title: const Text(
          'Privasi & Penghapusan Akun Absenkuy',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _showPrivacyInfoDialog(context),
            tooltip: 'Info kebijakan privasi & dukungan',
            icon: const Icon(
              Icons.help_outline_rounded,
              color: AppColors.textPrimary,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16, left: 4),
            child: Semantics(
              label: 'Ikon profil pengguna',
              child: const CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary,
                child: Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: AppColors.surface,
                ),
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: BlocBuilder<AccountDeletionCubit, AccountDeletionState>(
        builder: (context, state) {
          final cubit = context.read<AccountDeletionCubit>();
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildRetentionCard(context),
                const SizedBox(height: 16),
                _buildImpactCard(),
                const SizedBox(height: 16),
                _buildConsentCard(
                  checked: state.consentChecked,
                  enabled: !state.isSubmitting,
                  onToggle: () => cubit.setConsent(!state.consentChecked),
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar:
          BlocBuilder<AccountDeletionCubit, AccountDeletionState>(
        builder: (context, state) {
          final cubit = context.read<AccountDeletionCubit>();
          return SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SizedBox(
                height: AppTheme.minTouchTarget,
                child: FilledButton(
                  // ponytail: Step 4 akan menyisipkan dialog konfirmasi sebelum memanggil cubit.submit().
                  onPressed: state.canSubmit ? () => cubit.submit() : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.surface,
                    disabledBackgroundColor: AppColors.border,
                    disabledForegroundColor: AppColors.textSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.controlRadius,
                      ),
                    ),
                  ),
                  child: state.isSubmitting
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.surface,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Mengirim permintaan...',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 20),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Ajukan Penghapusan Akun',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRetentionCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Ringkasan Privasi & Retensi',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Foto selfie dan koordinat presensi hanya diakses pengurus UKM '
            'terkait dan dihapus otomatis setelah masa retensi berakhir.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _showPrivacyInfoDialog(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              minimumSize: const Size(0, AppTheme.minTouchTarget),
              foregroundColor: AppColors.primary,
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text(
              'Baca Kebijakan Privasi Publik',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImpactCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.errorTint,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.errorBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.errorText,
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
                child: const Icon(
                  Icons.warning_rounded,
                  color: AppColors.surface,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Dampak Penghapusan Akun',
                  style: TextStyle(
                    color: AppColors.errorText,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _impacts.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      _impacts[i].$1,
                      size: 18,
                      color: AppColors.errorText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _impacts[i].$2,
                      style: const TextStyle(
                        color: AppColors.errorText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConsentCard({
    required bool checked,
    required bool enabled,
    required VoidCallback onToggle,
  }) {
    const label = 'Saya memahami dampak penghapusan akun ini secara permanen';
    return Semantics(
      checked: checked,
      enabled: enabled,
      label: label,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: InkWell(
          onTap: enabled ? onToggle : null,
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTarget,
            ),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              border: Border.all(
                color: checked ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: checked ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: checked
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: AppColors.surface,
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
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
