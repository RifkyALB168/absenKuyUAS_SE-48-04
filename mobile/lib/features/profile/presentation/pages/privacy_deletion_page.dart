import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/database/database_helper.dart';
import '../../../auth/presentation/pages/login_page.dart';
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
          AccountDeletionCubit(repository ?? const ProfileRemoteDataSource())
            ..load(),
      child: _PrivacyDeletionView(
        onReauthenticate: onReauthenticate,
        onOpenPrivacyPolicy: onOpenPrivacyPolicy,
      ),
    );
  }
}

class _PrivacyDeletionView extends StatefulWidget {
  const _PrivacyDeletionView({this.onReauthenticate, this.onOpenPrivacyPolicy});

  final VoidCallback? onReauthenticate;
  final VoidCallback? onOpenPrivacyPolicy;

  @override
  State<_PrivacyDeletionView> createState() => _PrivacyDeletionViewState();
}

class _PrivacyDeletionViewState extends State<_PrivacyDeletionView> {
  String _lastCode = '';

  static const _impacts = [
    (
      Icons.person_off_outlined,
      '1. Profil dan akses ke seluruh UKM akan dicabut permanen',
    ),
    (
      Icons.no_photography_outlined,
      '2. Nama, username, NIM, foto selfie, lokasi, dan alasan izin akan dihapus',
    ),
    (
      Icons.fact_check_outlined,
      '3. Status dan waktu presensi tetap disimpan tanpa identitas untuk rekap UKM',
    ),
  ];

  void _showPrivacyInfoDialog(BuildContext context) {
    if (widget.onOpenPrivacyPolicy != null) {
      widget.onOpenPrivacyPolicy!();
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

  Future<void> _showConfirmDialog(BuildContext context) async {
    final cubit = context.read<AccountDeletionCubit>();
    if (!cubit.state.canSubmit) return;

    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _RecoveryCodeDialog(),
    );
    if (code == null || !mounted) return;
    _lastCode = code;
    await cubit.submit(recoveryCode: code);
  }

  Future<void> _confirmCancel(AccountDeletionCubit cubit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Penghapusan?'),
        content: const Text(
          'Akun Anda tetap aktif. Kode pemulihan sudah terpakai, jadi buat '
          'kode baru di Profil setelah ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Tutup'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await cubit.cancel();
    if (!mounted || cubit.isClosed || cubit.state.failure != null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Penghapusan akun dibatalkan.')),
      );
  }

  Future<void> _retry(AccountDeletionCubit cubit) => cubit.state.isScheduled
      ? cubit.cancel()
      : cubit.submit(recoveryCode: _lastCode);

  Future<void> _exitToLogin() async {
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
    return BlocConsumer<AccountDeletionCubit, AccountDeletionState>(
      listenWhen: (previous, current) =>
          current.status == AccountDeletionStatus.error &&
          current.failure != null &&
          (!current.failure!.isOffline || current.isScheduled) &&
          !current.failure!.isUnauthorized &&
          current.failure != previous.failure,
      listener: (context, state) {
        final failure = state.failure!;
        final cubit = context.read<AccountDeletionCubit>();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(failure.message),
              action: failure.canRetry
                  ? SnackBarAction(
                      label: 'Coba Lagi',
                      onPressed: () => _retry(cubit),
                    )
                  : null,
            ),
          );
      },
      builder: (context, state) {
        final cubit = context.read<AccountDeletionCubit>();
        final failure = state.failure;
        final isUnauthorized =
            state.status == AccountDeletionStatus.error &&
            (failure?.isUnauthorized ?? false);
        final isSubmitted = state.isScheduled;
        final showBottomBar = !isUnauthorized && !isSubmitted;

        return PopScope(
          canPop: !state.isSubmitting,
          child: Scaffold(
            backgroundColor: AppColors.surface,
            appBar: AppBar(
              toolbarHeight: MediaQuery.textScalerOf(context)
                  .scale(46)
                  .clamp(kToolbarHeight, 104.0),
              leading: const BackButton(color: AppColors.textPrimary),
              titleSpacing: 0,
              title: const Text(
                'Privasi & Penghapusan Akun Absenkuy',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppTypography.sectionSize,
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
                  padding: const EdgeInsets.only(
                    right: AppSpacing.lg,
                    left: AppSpacing.xs,
                  ),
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
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.border,
                ),
              ),
            ),
            body: isUnauthorized
                ? AppErrorView(
                    failure: failure!,
                    onReauthenticate: _exitToLogin,
                  )
                : isSubmitted
                ? _buildScheduledView(state, cubit)
                : _buildFormBody(context, state, cubit),
            bottomNavigationBar: showBottomBar
                ? _buildBottomBar(context, state)
                : null,
          ),
        );
      },
    );
  }

  Widget _buildFormBody(
    BuildContext context,
    AccountDeletionState state,
    AccountDeletionCubit cubit,
  ) {
    final failure = state.failure;
    final showOfflineBanner =
        state.status == AccountDeletionStatus.error &&
        (failure?.isOffline ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showOfflineBanner) AppOfflineBanner(onRetry: () => _retry(cubit)),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildRetentionCard(context),
                const SizedBox(height: AppSpacing.lg),
                _buildImpactCard(),
                const SizedBox(height: AppSpacing.lg),
                _buildConsentCard(
                  checked: state.consentChecked,
                  enabled: !state.isSubmitting,
                  onToggle: () => cubit.setConsent(!state.consentChecked),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduledView(
    AccountDeletionState state,
    AccountDeletionCubit cubit,
  ) {
    final executeAfter = state.result!.executeAfter!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.xl),
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.warningTint,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.schedule_rounded,
                size: 40,
                color: AppColors.warningText,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Text(
            'Penghapusan Akun Dijadwalkan',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: AppTypography.titleSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Akun dan data pribadi Anda akan dihapus setelah '
            '${_formatDate(executeAfter)}. Anda dapat membatalkannya sebelum '
            'tanggal itu.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppTypography.bodySize,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTarget,
            ),
            child: FilledButton(
              onPressed: () => Navigator.of(context).maybePop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
              child: const Text(
                'Kembali ke Profil',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTypography.sectionSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTarget,
            ),
            child: OutlinedButton(
              onPressed: state.isSubmitting
                  ? null
                  : () => _confirmCancel(cubit),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
              child: Text(
                state.isSubmitting ? 'Membatalkan...' : 'Batalkan Penghapusan',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: AppTypography.sectionSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, AccountDeletionState state) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTheme.minTouchTarget),
          child: FilledButton(
            onPressed: state.canSubmit
                ? () => _showConfirmDialog(context)
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.surface,
              disabledBackgroundColor: AppColors.border,
              disabledForegroundColor: AppColors.textSecondary,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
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
                      SizedBox(width: AppSpacing.md),
                      Flexible(
                        child: Text(
                          'Mengirim permintaan...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppTypography.sectionSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.delete_outline_rounded, size: 20),
                      SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          'Ajukan Penghapusan Akun',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.sectionSize,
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
  }

  Widget _buildRetentionCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Text(
                  'Ringkasan Privasi & Retensi',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppTypography.sectionSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Foto selfie dan koordinat presensi hanya diakses pengurus UKM '
            'terkait dan dihapus otomatis 180 hari setelah presensi.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppTypography.bodySize,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: () => _showPrivacyInfoDialog(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              minimumSize: const Size(0, AppTheme.minTouchTarget),
              foregroundColor: AppColors.primary,
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text(
              'Baca Kebijakan Privasi Publik',
              style: TextStyle(
                fontSize: AppTypography.bodySize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImpactCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Text(
                  'Dampak Penghapusan Akun',
                  style: TextStyle(
                    color: AppColors.errorText,
                    fontSize: AppTypography.sectionSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < _impacts.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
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
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      _impacts[i].$2,
                      style: const TextStyle(
                        color: AppColors.errorText,
                        fontSize: AppTypography.bodySize,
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
      container: true,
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
            padding: const EdgeInsets.all(AppSpacing.lg),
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
                const SizedBox(width: AppSpacing.lg),
                const Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: AppTypography.bodySize,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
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

String _formatDate(DateTime value) {
  const months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', //
    'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];
  final date = value.toLocal();
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// Meminta kode pemulihan sebagai bukti kepemilikan akun.
class _RecoveryCodeDialog extends StatefulWidget {
  const _RecoveryCodeDialog();

  @override
  State<_RecoveryCodeDialog> createState() => _RecoveryCodeDialogState();
}

class _RecoveryCodeDialogState extends State<_RecoveryCodeDialog> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _code.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Kode pemulihan wajib diisi.');
      return;
    }
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Konfirmasi Penghapusan Akun'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Akun dihapus permanen 7 hari setelah permintaan ini. Sebelum '
            'itu Anda dapat membatalkannya dari halaman ini.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppTypography.bodySize,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _code,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Kode Pemulihan Pribadi',
              hintText: 'XXXX-XXXX-XXXX-XXXX',
              helperText:
                  'Belum punya kode? Buat di Profil > Kode Pemulihan Pribadi.',
              helperMaxLines: 2,
              errorText: _error,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.controlRadius),
              ),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Batal'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.errorText,
          foregroundColor: AppColors.surface,
        ),
        onPressed: _submit,
        child: const Text('Ya, Ajukan'),
      ),
    ],
  );
}
