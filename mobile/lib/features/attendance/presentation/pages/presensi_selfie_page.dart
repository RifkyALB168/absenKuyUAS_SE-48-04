import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_field_error.dart';
import '../../../../core/widgets/app_status_badge.dart';
import '../../data/datasources/selfie_camera.dart';
import '../../domain/attendance_check.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/repositories/selfie_repository.dart';
import '../bloc/selfie_cubit.dart';
import '../bloc/selfie_state.dart';
import '../widgets/attendance_issue_dialog.dart';
import '../widgets/presensi_berhasil_dialog.dart';

class PresensiSelfiePage extends StatelessWidget {
  const PresensiSelfiePage({
    super.key,
    required this.event,
    required this.check,
    required this.locate,
    this.attendanceRepository,
    this.onReauthenticate,
    this.camera,
  });

  final AttendanceEvent event;
  final AttendanceCheck check;
  final Future<AttendancePosition> Function() locate;
  final AttendanceRepository? attendanceRepository;
  final VoidCallback? onReauthenticate;
  final SelfieRepository? camera;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => SelfieCubit(camera ?? SelfieCamera())..recoverPhoto(),
    child: BlocConsumer<SelfieCubit, SelfieState>(
      listener: (context, state) async {
        if (state.issue case final issue?) {
          await showAttendanceIssue(context, event, issue);
          return;
        }
        if (state.submitted) {
          await showDialog<void>(
            context: context,
            builder: (_) => const PresensiBerhasilDialog(),
          );
          if (context.mounted) Navigator.of(context).maybePop(true);
          return;
        }
      },
      builder: (context, state) => PopScope(
        canPop: !state.isSubmitting,
        child: _buildPage(context, state),
      ),
    ),
  );

  Widget _buildPage(BuildContext context, SelfieState state) {
    final repository = attendanceRepository;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Tutup presensi',
          icon: const Icon(Icons.close_rounded),
          onPressed: state.isSubmitting
              ? null
              : () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Selfie Presensi',
          style: TextStyle(
            fontSize: AppTypography.sectionSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Bantuan presensi',
            icon: const Icon(Icons.help_outline_rounded, size: 22),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Panduan foto selfie'),
                content: const Text(
                  'Posisikan wajah di tengah kamera dan pastikan pencahayaan cukup.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Mengerti'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _PhotoProgress(state: state),
                  _CameraPreview(photo: state.photo, isBusy: state.isBusy),
                  _ValidationCard(event: event, check: check),
                  _PhotoControls(
                    state: state,
                    onReauthenticate: onReauthenticate,
                    onSubmit: repository == null || event.isDemo
                        ? null
                        : () => context.read<SelfieCubit>().submit(
                            event: event,
                            locate: locate,
                            repository: repository,
                          ),
                    unavailableMessage: event.isDemo
                        ? 'Kegiatan demo. Selfie hanya digunakan untuk pratinjau.'
                        : 'Pengiriman presensi belum tersedia. Coba buka ulang kegiatan.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoProgress extends StatelessWidget {
  const _PhotoProgress({required this.state});
  final SelfieState state;
  @override
  Widget build(BuildContext context) {
    final current = state.submitted
        ? 3
        : state.isSubmitting
        ? 2
        : state.photo != null
        ? 1
        : 0;
    const labels = ['1. Ambil foto', '2. Periksa foto', '3. Kirim presensi'];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (var i = 0; i < labels.length; i++)
          AppStatusBadge(
            label: labels[i],
            icon: i < current
                ? Icons.check_circle_outline
                : Icons.radio_button_unchecked,
            color: i <= current ? AppColors.primary : AppColors.textSecondary,
            background: i <= current
                ? AppColors.primaryTint
                : AppColors.surface,
          ),
      ],
    );
  }
}

class _CameraPreview extends StatelessWidget {
  const _CameraPreview({required this.photo, required this.isBusy});
  final File? photo;
  final bool isBusy;
  @override
  Widget build(BuildContext context) => Semantics(
    label: photo == null ? 'Belum ada foto selfie' : 'Hasil foto selfie',
    child: AspectRatio(
      aspectRatio: 1,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.textPrimary,
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo != null)
              Image.file(
                photo!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Center(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Text(
                      'Foto tidak dapat ditampilkan. Silakan foto ulang.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              )
            else
              const Center(
                child: Padding(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 48,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: AppSpacing.md),
                      Text(
                        'Belum ada foto',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: AppTypography.sectionSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (isBusy)
              const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ValidationCard extends StatelessWidget {
  const _ValidationCard({required this.event, required this.check});

  final AttendanceEvent event;
  final AttendanceCheck check;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pemeriksaan lokasi awal',
            style: TextStyle(
              color: _muted,
              fontSize: AppTypography.captionSize,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Lokasi diperiksa kembali saat presensi dikirim.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: _ValidationItem(
                  icon: Icons.verified_outlined,
                  title: 'Jarak ke kegiatan',
                  subtitle:
                      '${check.distance.toStringAsFixed(1)} m / ${event.radiusMeters} m',
                ),
              ),
              Expanded(
                child: _ValidationItem(
                  icon: Icons.my_location,
                  title: 'Akurasi GPS',
                  subtitle: '±${check.position.accuracy.toStringAsFixed(1)} m',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ValidationItem extends StatelessWidget {
  const _ValidationItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.md,
    ),
    decoration: BoxDecoration(
      color: AppColors.primaryTint,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      spacing: 4,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: AppTypography.captionSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: AppTypography.captionSize,
          ),
        ),
      ],
    ),
  );
}

class _PhotoControls extends StatelessWidget {
  const _PhotoControls({
    required this.state,
    required this.onSubmit,
    required this.onReauthenticate,
    required this.unavailableMessage,
  });
  final SelfieState state;
  final VoidCallback? onSubmit;
  final VoidCallback? onReauthenticate;
  final String unavailableMessage;

  @override
  Widget build(BuildContext context) {
    final captureDisabled = state.isBusy || state.retrying || state.isFinished;
    final status = state.submitted
        ? 'Presensi berhasil dikirim'
        : state.isSubmitting
        ? 'Sedang mengirim presensi'
        : state.photo == null
        ? 'Belum ada foto'
        : 'Foto belum dikirim';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: AppStatusBadge(
              label: status,
              icon: state.submitted
                  ? Icons.check_circle_outline
                  : state.isSubmitting
                  ? Icons.cloud_upload_outlined
                  : state.photo == null
                  ? Icons.photo_camera_outlined
                  : Icons.image_outlined,
              color: state.submitted
                  ? AppColors.successText
                  : state.photo == null || state.isSubmitting
                  ? AppColors.primary
                  : AppColors.warningText,
              background: state.submitted
                  ? AppColors.successTint
                  : state.photo == null || state.isSubmitting
                  ? AppColors.primaryTint
                  : AppColors.warningTint,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            state.photo == null
                ? 'Pastikan wajah terlihat jelas dan pencahayaan cukup.'
                : 'Periksa hasil foto. Presensi baru tercatat setelah pengiriman berhasil.',
            style: AppTypography.body,
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.error != null && state.submitBlock == null) ...[
            AppFieldError(message: state.error),
            const SizedBox(height: AppSpacing.md),
          ],
          OutlinedButton.icon(
            key: const Key('selfie-capture'),
            onPressed: captureDisabled
                ? null
                : () => context.read<SelfieCubit>().takePhoto(),
            icon: Icon(
              state.photo == null ? Icons.photo_camera_outlined : Icons.refresh,
            ),
            label: Text(
              state.photo == null ? 'Ambil foto selfie' : 'Foto ulang',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(
            key: const Key('selfie-submit'),
            onPressed: switch (state.submitBlock) {
              AttendanceSubmitBlock.sessionExpired => onReauthenticate,
              AttendanceSubmitBlock.alreadyRecorded => () => Navigator.of(
                context,
              ).maybePop(true),
              null
                  when state.photo == null || state.isBusy || state.submitted =>
                null,
              null => onSubmit,
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state.isSubmitting) ...[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(
                  child: Text(switch (state.submitBlock) {
                    AttendanceSubmitBlock.sessionExpired => 'Masuk Ulang',
                    AttendanceSubmitBlock.alreadyRecorded =>
                      'Kembali ke Kegiatan',
                    null when state.isSubmitting => 'Mengirim presensi…',
                    null when state.retrying => 'Coba Kirim Lagi',
                    null => 'Kirim Presensi Sekarang',
                  }, textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
          if (state.submitBlock != null || onSubmit == null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              state.submitBlock != null
                  ? state.error ?? unavailableMessage
                  : unavailableMessage,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _background = AppColors.background;
const _ink = AppColors.textPrimary;
const _muted = AppColors.textSecondary;
