import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/account_identity.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/entities/join_request.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/groups_cubit.dart';
import '../bloc/join_requests_cubit.dart';
import '../widgets/group_card.dart';
import '../widgets/join_code_card.dart';

/// Kode UKM dan antrean permintaan bergabung untuk Pengurus (KHA-02).
class JoinRequestsPage extends StatelessWidget {
  const JoinRequestsPage({
    super.key,
    required this.group,
    required this.repository,
    this.onReauthenticate,
  });

  final Ukm group;
  final GroupRepository repository;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) => BlocProvider<JoinRequestsCubit>(
    create: (_) => JoinRequestsCubit(repository, group.id)..load(),
    child: _JoinRequestsView(
      group: group,
      repository: repository,
      onReauthenticate: onReauthenticate,
    ),
  );
}

class _JoinRequestsView extends StatelessWidget {
  const _JoinRequestsView({
    required this.group,
    required this.repository,
    this.onReauthenticate,
  });

  final Ukm group;
  final GroupRepository repository;
  final VoidCallback? onReauthenticate;

  Future<void> _decide(
    BuildContext context,
    GroupJoinRequest request, {
    required bool approve,
  }) async {
    final cubit = context.read<JoinRequestsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    if (!approve) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Tolak ${request.name}?'),
          content: Text(
            '${request.name} tidak mendapat akses ke ${group.name}. '
            'Dia tetap dapat mengajukan ulang memakai Kode UKM.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.errorText),
              child: const Text('Tolak'),
            ),
          ],
        ),
      );
      if (confirmed != true || cubit.isClosed) return;
    }

    final failure = await cubit.decide(request, approve: approve);
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ??
              (approve
                  ? '${request.name} sekarang menjadi Anggota ${group.name}.'
                  : 'Permintaan ${request.name} ditolak.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<JoinRequestsCubit>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Permintaan Bergabung')),
      body: SafeArea(
        child: BlocBuilder<JoinRequestsCubit, JoinRequestsState>(
          builder: (context, state) {
            final failure = state.failure;
            if (failure != null &&
                state.requests.isEmpty &&
                (failure.isForbidden || failure.isUnauthorized)) {
              return AppErrorView(
                failure: failure,
                onRetry: cubit.load,
                onReauthenticate: onReauthenticate,
                onAction: failure.isForbidden
                    ? () => Navigator.of(context).maybePop()
                    : null,
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  JoinCodeCard(
                    groupId: group.id,
                    groupName: group.name,
                    repository: repository,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    state.status == GroupLoadStatus.loaded
                        ? 'Menunggu Persetujuan (${state.requests.length})'
                        : 'Menunggu Persetujuan',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: AppTypography.sectionSize,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (state.status == GroupLoadStatus.loading)
                    const AppLoadingView(
                      message: 'Memuat permintaan...',
                      compact: true,
                    )
                  else if (failure != null && state.requests.isEmpty)
                    AppErrorView(
                      failure: failure,
                      onRetry: cubit.load,
                      onReauthenticate: onReauthenticate,
                      physics: const NeverScrollableScrollPhysics(),
                    )
                  else ...[
                    if (failure != null)
                      AppOfflineBanner(
                        message: failure.title,
                        onRetry: cubit.refresh,
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      ),
                    if (state.requests.isEmpty)
                      const AppStateView.empty(
                        icon: Icons.how_to_reg_outlined,
                        title: 'Belum Ada Permintaan',
                        message:
                            'Permintaan dari calon anggota yang memakai Kode '
                            'UKM akan muncul di sini.',
                        physics: NeverScrollableScrollPhysics(),
                      ),
                    for (final request in state.requests)
                      _RequestTile(
                        request: request,
                        isDeciding: state.decidingId == request.id,
                        onApprove: state.decidingId == null
                            ? () => _decide(context, request, approve: true)
                            : null,
                        onReject: state.decidingId == null
                            ? () => _decide(context, request, approve: false)
                            : null,
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({
    required this.request,
    required this.isDeciding,
    this.onApprove,
    this.onReject,
  });

  final GroupJoinRequest request;
  final bool isDeciding;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final requestedAt = DateFormat('dd/MM/yyyy HH:mm')
        .format(request.requestedAt.toLocal());
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: GroupCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.name,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (accountIdentity(request.username, request.nim)
                case final identity?)
              Text(
                identity,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppTypography.bodySize,
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Diajukan $requestedAt',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: AppTypography.bodySize,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.errorText,
                      minimumSize: const Size(0, AppTheme.minTouchTarget),
                    ),
                    child: Text(
                      'Tolak',
                      semanticsLabel: 'Tolak permintaan ${request.name}',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppLoadingButton(
                    label: isDeciding ? 'Memproses' : 'Setujui',
                    isLoading: isDeciding,
                    onPressed: onApprove,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
