import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/join_group_cubit.dart';
import '../widgets/group_card.dart';
import '../widgets/join_code_card.dart';

/// Gabung UKM memakai Kode UKM permanen (KHA-02).
///
/// Pengguna memasukkan kode, melihat nama UKM, lalu mengonfirmasi permintaan.
/// Akses baru terbuka setelah Pengurus menyetujui. Menutup diri dengan `true`
/// jika ada permintaan yang mungkin tercatat di server.
class JoinGroupPage extends StatelessWidget {
  const JoinGroupPage({
    super.key,
    required this.repository,
    this.onReauthenticate,
  });

  final GroupRepository repository;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) => BlocProvider<JoinGroupCubit>(
    create: (_) => JoinGroupCubit(repository),
    child: _JoinGroupView(onReauthenticate: onReauthenticate),
  );
}

class _JoinGroupView extends StatefulWidget {
  const _JoinGroupView({this.onReauthenticate});

  final VoidCallback? onReauthenticate;

  @override
  State<_JoinGroupView> createState() => _JoinGroupViewState();
}

class _JoinGroupViewState extends State<_JoinGroupView> {
  final _controller = TextEditingController();
  String? _formatError;

  /// Pengiriman yang terputus bisa saja sudah tercatat di server.
  bool _mayHaveSubmitted = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _lookup() {
    final code = normalizeJoinCode(_controller.text);
    if (code == null) {
      setState(
        () => _formatError =
            'Kode UKM terdiri dari $joinCodeLength huruf/angka, '
            'mis. ABCD-EFGH.',
      );
      return;
    }
    setState(() => _formatError = null);
    FocusScope.of(context).unfocus();
    context.read<JoinGroupCubit>().lookup(code);
  }

  Future<void> _submit() {
    setState(() => _mayHaveSubmitted = true);
    return context.read<JoinGroupCubit>().submit();
  }

  void _changeCode() {
    _controller.clear();
    context.read<JoinGroupCubit>().reset();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<JoinGroupCubit, JoinGroupState>(
      builder: (context, state) {
        return PopScope<bool>(
          // Tombol kembali sistem ditangani sendiri supaya tetap menyerahkan
          // hasil, dan diabaikan selama permintaan sedang dikirim.
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !state.isBusy) {
              Navigator.of(context).pop(_mayHaveSubmitted);
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: const Text('Gabung UKM'),
              leading: BackButton(
                onPressed: state.isBusy
                    ? null
                    : () => Navigator.of(context).pop(_mayHaveSubmitted),
              ),
            ),
            body: SafeArea(
              child: switch (state.step) {
                JoinGroupStep.submitted => _SubmittedView(
                  request: state.request!,
                  onDone: () => Navigator.of(context).pop(true),
                ),
                JoinGroupStep.confirm ||
                JoinGroupStep.submitting => _ConfirmView(
                  preview: state.preview!,
                  failure: state.failure,
                  isSubmitting: state.step == JoinGroupStep.submitting,
                  onSubmit: _submit,
                  onChangeCode: _changeCode,
                  onReauthenticate: widget.onReauthenticate,
                ),
                JoinGroupStep.input || JoinGroupStep.lookingUp => _CodeInput(
                  controller: _controller,
                  isLoading: state.step == JoinGroupStep.lookingUp,
                  formatError: _formatError,
                  failure: state.failure,
                  onLookup: _lookup,
                  onChanged: () {
                    if (_formatError != null) {
                      setState(() => _formatError = null);
                    }
                  },
                  onReauthenticate: widget.onReauthenticate,
                ),
              },
            ),
          ),
        );
      },
    );
  }
}

class _CodeInput extends StatelessWidget {
  const _CodeInput({
    required this.controller,
    required this.isLoading,
    required this.onLookup,
    required this.onChanged,
    this.formatError,
    this.failure,
    this.onReauthenticate,
  });

  final TextEditingController controller;
  final bool isLoading;
  final VoidCallback onLookup;
  final VoidCallback onChanged;
  final String? formatError;
  final AppFailure? failure;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    if (failure != null && failure.isUnauthorized) {
      return AppErrorView(failure: failure, onReauthenticate: onReauthenticate);
    }
    // Kode salah atau UKM nonaktif tampil di kolom isian. Gangguan jaringan
    // tampil sebagai banner supaya tidak dikira kode yang salah.
    final fieldError =
        formatError ??
        (failure != null &&
                (failure.code == AppErrorCode.invalidJoinCode ||
                    failure.code == AppErrorCode.groupInactive ||
                    failure.code == AppErrorCode.tooManyRequests)
            ? failure.message
            : null);
    final banner = fieldError == null ? failure : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Masukkan Kode UKM',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: AppTypography.titleSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Minta Kode UKM ke Pengurus. Setelah Anda mengirim permintaan, '
            'Pengurus perlu menyetujuinya sebelum kegiatan UKM terlihat.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (banner != null)
            AppOfflineBanner(
              message: banner.message,
              onRetry: isLoading ? null : onLookup,
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
            ),
          TextField(
            controller: controller,
            enabled: !isLoading,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onLookup(),
            style: const TextStyle(
              fontSize: AppTypography.titleSize,
              letterSpacing: 2,
            ),
            decoration: InputDecoration(
              labelText: 'Kode UKM',
              hintText: 'ABCD-EFGH',
              helperText: 'Bukan Kode Pemulihan Akun pribadi Anda.',
              errorText: fieldError,
              errorMaxLines: 3,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppLoadingButton(
            label: isLoading ? 'Mencari UKM' : 'Cari UKM',
            isLoading: isLoading,
            onPressed: onLookup,
          ),
        ],
      ),
    );
  }
}

class _ConfirmView extends StatelessWidget {
  const _ConfirmView({
    required this.preview,
    required this.isSubmitting,
    required this.onSubmit,
    required this.onChangeCode,
    this.failure,
    this.onReauthenticate,
  });

  final JoinCodePreview preview;
  final bool isSubmitting;
  final VoidCallback onSubmit;
  final VoidCallback onChangeCode;
  final AppFailure? failure;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    if (failure != null && failure.isUnauthorized) {
      return AppErrorView(failure: failure, onReauthenticate: onReauthenticate);
    }
    final description = preview.description?.trim() ?? '';
    final (note, canSubmit) = preview.isMember
        ? ('Anda sudah menjadi anggota UKM ini.', false)
        : switch (preview.requestStatus) {
            JoinRequestStatus.pending => (
              'Permintaan Anda sudah dikirim dan menunggu persetujuan Pengurus.',
              false,
            ),
            JoinRequestStatus.rejected => (
              'Permintaan sebelumnya ditolak. Anda dapat mengajukan ulang.',
              true,
            ),
            _ => (
              'Pengurus akan meninjau nama dan akun Anda sebelum menyetujui.',
              true,
            ),
          };

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (failure != null)
            AppOfflineBanner(
              message: failure.message,
              onRetry: canSubmit && !isSubmitting ? onSubmit : null,
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
            ),
          GroupCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bergabung ke',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  preview.groupName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppTypography.titleSize,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    description,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                if (preview.requestStatus != null && !preview.isMember) ...[
                  const SizedBox(height: AppSpacing.md),
                  JoinRequestStatusBadge(status: preview.requestStatus!),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  note,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (canSubmit) ...[
            AppLoadingButton(
              label: isSubmitting ? 'Mengirim Permintaan' : 'Kirim Permintaan',
              isLoading: isSubmitting,
              onPressed: onSubmit,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppLoadingButton(
            label: 'Ganti Kode',
            outlined: true,
            onPressed: isSubmitting ? null : onChangeCode,
          ),
        ],
      ),
    );
  }
}

class _SubmittedView extends StatelessWidget {
  const _SubmittedView({required this.request, required this.onDone});

  final MyJoinRequest request;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => AppStateView(
    icon: Icons.hourglass_top_rounded,
    iconColor: AppColors.warningText,
    iconBackgroundColor: AppColors.warningTint,
    title: 'Permintaan Terkirim',
    message:
        'Permintaan bergabung ke ${request.groupName} menunggu persetujuan '
        'Pengurus. Kegiatan UKM akan muncul setelah disetujui.',
    actionLabel: 'Selesai',
    onAction: onDone,
    liveRegion: true,
  );
}
