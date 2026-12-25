import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../../event/domain/repositories/event_repository.dart';
import '../../../history/domain/repositories/history_repository.dart';
import '../../../history/presentation/widgets/activity_score_card.dart';
import '../../domain/entities/invitation.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/groups_cubit.dart';
import '../widgets/beranda_events_section.dart';
import '../widgets/group_card.dart';
import 'accept_invitation_page.dart';
import 'manage_group_page.dart';

/// Daftar UKM yang diikuti dan pemilihan UKM aktif (M2).
///
/// Membutuhkan [GroupsCubit] di atasnya supaya halaman lain dapat membaca UKM
/// aktif yang sama.
class MyGroupsPage extends StatelessWidget {
  const MyGroupsPage({
    super.key,
    required this.repository,
    this.attendanceRepository,
    this.eventRepository,
    this.historyRepository,
    this.onReauthenticate,
  });

  final GroupRepository repository;
  final AttendanceRepository? attendanceRepository;
  final EventRepository? eventRepository;
  final HistoryRepository? historyRepository;
  final VoidCallback? onReauthenticate;

  Future<void> _openManage(BuildContext context, Ukm group) async {
    final cubit = context.read<GroupsCubit>();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ManageGroupPage(
          repository: repository,
          initialGroupId: group.id,
          onReauthenticate: onReauthenticate,
        ),
      ),
    );
    // Jumlah anggota atau hak akses bisa berubah selama halaman dibuka.
    if (!cubit.isClosed) await cubit.refresh();
  }

  // Sementara tautan ditempel manual sampai tautan email membuka aplikasi.
  Future<void> _openInvitation(BuildContext context) async {
    final cubit = context.read<GroupsCubit>();
    final navigator = Navigator.of(context);
    final token = await showDialog<String>(
      context: context,
      builder: (_) => const _InvitationLinkDialog(),
    );
    if (token == null || !navigator.mounted) return;
    final groupId = await navigator.push<int>(
      MaterialPageRoute<int>(
        builder: (_) => AcceptInvitationPage(
          token: token,
          repository: repository,
          onReauthenticate: onReauthenticate,
        ),
      ),
    );
    if (cubit.isClosed) return;
    if (groupId != null) cubit.select(groupId);
    // Penerimaan yang terputus bisa saja sudah tercatat di server.
    await cubit.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GroupsCubit>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('UKM Saya'),
        actions: [
          IconButton(
            onPressed: () => _openInvitation(context),
            tooltip: 'Buka undangan',
            icon: const Icon(Icons.mail_outline_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<GroupsCubit, GroupsState>(
          builder: (context, state) {
            if (state.status == GroupLoadStatus.loading) {
              return const AppLoadingView(message: 'Memuat daftar UKM...');
            }
            final failure = state.failure;
            if (failure != null &&
                (state.groups.isEmpty || failure.isUnauthorized)) {
              return AppErrorView(
                failure: failure,
                onRetry: cubit.load,
                onReauthenticate: onReauthenticate,
              );
            }

            return Column(
              children: [
                if (failure != null)
                  AppOfflineBanner(
                    message: failure.title,
                    onRetry: cubit.refresh,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: cubit.refresh,
                    child: state.groups.isEmpty
                        ? AppStateView.empty(
                            icon: Icons.groups_outlined,
                            title: 'Belum Bergabung ke UKM',
                            message:
                                'Minta Pengurus UKM mengirim undangan ke email '
                                'akun Anda. Salin tautannya, lalu ketuk ikon '
                                'amplop di kanan atas.',
                            actionLabel: 'Periksa Lagi',
                            onAction: cubit.load,
                          )
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            children: [
                              if (state.active != null &&
                                  historyRepository != null)
                                ActivityScoreCard(
                                  groupId: state.active!.id,
                                  groupName: state.active!.name,
                                  repository: historyRepository!,
                                  onReauthenticate: onReauthenticate,
                                ),
                              if (state.active != null)
                                BerandaEventsSection(
                                  group: state.active!,
                                  attendanceRepository:
                                      attendanceRepository,
                                  eventRepository: eventRepository,
                                  onReauthenticate: onReauthenticate,
                                ),
                              for (final group in state.groups)
                                _GroupItem(
                                  group: group,
                                  isActive: group.id == state.active?.id,
                                  onSelect: () => cubit.select(group.id),
                                  onManage: group.isManaged
                                      ? () => _openManage(context, group)
                                      : null,
                                ),
                            ],
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _InvitationLinkDialog extends StatefulWidget {
  const _InvitationLinkDialog();

  @override
  State<_InvitationLinkDialog> createState() => _InvitationLinkDialogState();
}

class _InvitationLinkDialogState extends State<_InvitationLinkDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final token = invitationTokenFrom(_controller.text);
    if (token == null) {
      setState(() => _error = 'Tautan undangan tidak dikenali.');
      return;
    }
    Navigator.of(context).pop(token);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: AppColors.surface,
    scrollable: true,
    title: const Text('Buka Undangan'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      autocorrect: false,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: 'Tautan undangan',
        helperText: 'Tempel tautan dari email undangan.',
        helperMaxLines: 2,
        errorText: _error,
        errorMaxLines: 2,
        border: const OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Batal'),
      ),
      TextButton(onPressed: _submit, child: const Text('Buka')),
    ],
  );
}

class _GroupItem extends StatelessWidget {
  const _GroupItem({
    required this.group,
    required this.isActive,
    required this.onSelect,
    this.onManage,
  });

  final Ukm group;
  final bool isActive;
  final VoidCallback onSelect;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final description = group.description?.trim() ?? '';
    final statusColor = isActive ? AppColors.primary : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GroupCard(
        highlighted: isActive,
        onTap: isActive ? null : onSelect,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              group.name,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                RoleBadge(role: group.role),
                Text(
                  '${group.memberCount} anggota aktif',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  isActive ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 20,
                  color: statusColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isActive ? 'UKM aktif' : 'Ketuk untuk memilih',
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (onManage != null) ...[
              const SizedBox(height: 12),
              AppLoadingButton(
                label: 'Kelola UKM',
                outlined: true,
                onPressed: onManage,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
