import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/accept_invitation_cubit.dart';

/// Konfirmasi penerimaan undangan (M2).
///
/// Dibuka dengan token dari tautan email setelah pengguna masuk. Menutup diri
/// dengan ID UKM jika pengguna sudah bergabung.
class AcceptInvitationPage extends StatelessWidget {
  const AcceptInvitationPage({
    super.key,
    required this.token,
    required this.repository,
    this.onReauthenticate,
  });

  final String token;
  final GroupRepository repository;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AcceptInvitationCubit>(
      create: (_) => AcceptInvitationCubit(repository, token)..load(),
      child: BlocBuilder<AcceptInvitationCubit, AcceptInvitationState>(
        builder: (context, state) {
          final preview = state.preview;
          return PopScope<int>(
            // Tombol kembali setelah bergabung tetap menyerahkan ID UKM.
            canPop:
                state.status != AcceptInvitationStatus.accepting &&
                state.status != AcceptInvitationStatus.accepted,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && state.status == AcceptInvitationStatus.accepted) {
                Navigator.of(context).pop(preview?.groupId);
              }
            },
            child: Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(title: const Text('Undangan UKM')),
              body: SafeArea(
                child: switch (state.status) {
                  AcceptInvitationStatus.loading => const AppLoadingView(
                    message: 'Memeriksa undangan...',
                  ),
                  AcceptInvitationStatus.error => _ErrorView(
                    failure: state.failure!,
                    onReauthenticate: onReauthenticate,
                  ),
                  AcceptInvitationStatus.accepted => AppStateView(
                    icon: Icons.check_circle_rounded,
                    iconColor: AppColors.successText,
                    iconBackgroundColor: AppColors.successTint,
                    title: 'Anda Sudah Bergabung',
                    message: '${preview!.groupName} sekarang ada di UKM Saya.',
                    actionLabel: 'Lihat UKM Saya',
                    onAction: () => Navigator.of(context).pop(preview.groupId),
                    liveRegion: true,
                  ),
                  _ => _PreviewView(
                    preview: preview!,
                    isAccepting:
                        state.status == AcceptInvitationStatus.accepting,
                  ),
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PreviewView extends StatelessWidget {
  const _PreviewView({required this.preview, required this.isAccepting});

  final InvitationPreview preview;
  final bool isAccepting;

  @override
  Widget build(BuildContext context) {
    final inviter = preview.invitedBy;
    final expiry = DateFormat('dd/MM/yyyy HH:mm')
        .format(preview.expiresAt.toLocal());
    return Column(
      children: [
        Expanded(
          child: AppStateView(
            icon: Icons.groups_rounded,
            iconColor: AppColors.primary,
            iconBackgroundColor: AppColors.primaryTint,
            title: 'Bergabung ke ${preview.groupName}?',
            message:
                '${inviter == null ? 'Anda diundang' : '$inviter mengundang Anda'} '
                'menjadi anggota.\nBerlaku sampai $expiry.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              AppLoadingButton(
                label: 'Terima Undangan',
                isLoading: isAccepting,
                onPressed: context.read<AcceptInvitationCubit>().accept,
              ),
              const SizedBox(height: 8),
              AppLoadingButton(
                label: 'Nanti Saja',
                outlined: true,
                onPressed: isAccepting
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.failure, this.onReauthenticate});

  final AppFailure failure;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) {
    // Alasan penolakan dan langkah berikutnya sudah dijelaskan oleh server.
    if (const {403, 404, 410}.contains(failure.statusCode)) {
      return AppStateView(
        icon: Icons.mail_lock_outlined,
        iconColor: AppColors.errorText,
        iconBackgroundColor: AppColors.errorTint,
        title: 'Undangan Tidak Dapat Dipakai',
        message: failure.message,
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).pop(),
        outlinedAction: true,
        liveRegion: true,
      );
    }
    return AppErrorView(
      failure: failure,
      onRetry: context.read<AcceptInvitationCubit>().load,
      onReauthenticate: onReauthenticate,
    );
  }
}
