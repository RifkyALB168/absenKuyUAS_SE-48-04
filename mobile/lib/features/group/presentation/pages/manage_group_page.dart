import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/account_identity.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../leave/data/leave_remote_datasource.dart';
import '../../../leave/domain/leave.dart';
import '../../../leave/presentation/leaves_page.dart';
import '../../../notification/reminder_scope.dart';
import '../../../notification/reminder_sync.dart';
import '../../../recap/data/recap_remote_datasource.dart';
import '../../../recap/domain/recap_repository.dart';
import '../../../recap/presentation/pages/recap_events_page.dart';
import '../../data/datasources/group_remote_datasource.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/groups_cubit.dart';
import '../bloc/members_cubit.dart';
import '../widgets/group_card.dart';
import '../widgets/join_code_card.dart';
import 'join_requests_page.dart';

/// Kelola UKM untuk Pengurus (M2).
///
/// Dapat dibuka dari daftar UKM atau dipasang sebagai halaman awal login UKM.
/// Hanya menampilkan UKM dengan hak Pengurus dari server.
class ManageGroupPage extends StatelessWidget {
  const ManageGroupPage({
    super.key,
    this.repository = const GroupRemoteDataSource(),
    this.recapRepository = const RecapRemoteDataSource(),
    this.leaveRepository = const LeaveRemoteDataSource(),
    this.initialGroupId,
    this.onReauthenticate,
    this.onSignOut,
    this.onOpenEvents,
    this.reminders,
  });

  final GroupRepository repository;
  final RecapRepository recapRepository;
  final LeaveRepository leaveRepository;
  final int? initialGroupId;
  final VoidCallback? onReauthenticate;
  final VoidCallback? onSignOut;

  /// Pintasan tampil nonaktif selama halaman tujuannya belum dipasang.
  final ValueChanged<Ukm>? onOpenEvents;

  /// Diisi saat halaman ini menjadi awal sesi (login UKM). Jika dibuka dari
  /// halaman utama, pengingat sudah disinkronkan di sana.
  final ReminderSync? reminders;

  Future<void> _openJoinRequests(BuildContext context, Ukm group) async {
    final members = context.read<MembersCubit>();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => JoinRequestsPage(
          group: group,
          repository: repository,
          onReauthenticate: onReauthenticate,
        ),
      ),
    );
    // Permintaan yang disetujui menambah daftar anggota.
    if (!members.isClosed) await members.refresh();
  }

  void _openRecap(BuildContext context, Ukm group) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RecapEventsPage(
          group: group,
          repository: recapRepository,
          onReauthenticate: onReauthenticate,
        ),
      ),
    );
  }

  void _openLeaves(BuildContext context, Ukm group) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LeavesPage(
          group: group,
          repository: leaveRepository,
          onReauthenticate: onReauthenticate,
        ),
      ),
    );
  }

  Widget _withReminders(Widget child) => switch (reminders) {
    final reminders? => ReminderScope(reminders: reminders, child: child),
    null => child,
  };

  @override
  Widget build(BuildContext context) {
    return BlocProvider<GroupsCubit>(
      create: (_) =>
          GroupsCubit(repository, selectedId: initialGroupId)..load(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Kelola UKM'),
          actions: [
            if (onSignOut != null)
              IconButton(
                tooltip: 'Keluar dari akun',
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded),
              ),
          ],
        ),
        body: SafeArea(
          child: _withReminders(
            BlocBuilder<GroupsCubit, GroupsState>(
              builder: (context, state) {
                final cubit = context.read<GroupsCubit>();
                if (state.status == GroupLoadStatus.loading) {
                  return const AppLoadingView(message: 'Memuat UKM...');
                }
                final failure = state.failure;
                final group = state.activeManaged;
                if (failure != null &&
                    (group == null || failure.isUnauthorized)) {
                  return AppErrorView(
                    failure: failure,
                    onRetry: cubit.load,
                    onReauthenticate: onReauthenticate,
                  );
                }
                if (group == null) {
                  return AppErrorView.accessDenied(
                    message: 'Akun ini tidak memiliki akses Pengurus di UKM mana pun.',
                    actionLabel: onSignOut == null ? 'Kembali' : 'Masuk Ulang',
                    onAction:
                        onSignOut ??
                        (Navigator.of(context).canPop()
                            ? () => Navigator.of(context).pop()
                            : null),
                  );
                }

                return BlocProvider<MembersCubit>(
                  // Cubit baru per UKM, jadi data UKM lain tidak ikut tampil.
                  key: ValueKey(group.id),
                  create: (_) => MembersCubit(repository, group.id)..load(),
                  // Builder memberi context di bawah MembersCubit.
                  child: Builder(
                    builder: (context) => _ManageGroupView(
                      group: group,
                      managed: state.managed,
                      repository: repository,
                      onReauthenticate: onReauthenticate,
                      shortcuts: [
                        (
                          'Permintaan Anggota',
                          Icons.how_to_reg_outlined,
                          (group) => _openJoinRequests(context, group),
                        ),
                        ('Kegiatan', Icons.event_outlined, onOpenEvents),
                        (
                          'Tinjau Izin',
                          Icons.assignment_outlined,
                          (group) => _openLeaves(context, group),
                        ),
                        (
                          'Rekap',
                          Icons.bar_chart_rounded,
                          (group) => _openRecap(context, group),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

typedef _Shortcut = (String, IconData, ValueChanged<Ukm>?);

class _ManageGroupView extends StatelessWidget {
  const _ManageGroupView({
    required this.group,
    required this.managed,
    required this.shortcuts,
    required this.repository,
    this.onReauthenticate,
  });

  final Ukm group;
  final List<Ukm> managed;
  final List<_Shortcut> shortcuts;
  final GroupRepository repository;
  final VoidCallback? onReauthenticate;

  Future<void> _refresh(BuildContext context) => Future.wait([
    context.read<GroupsCubit>().refresh(),
    context.read<MembersCubit>().refresh(),
  ]);

  Future<void> _confirmRevoke(BuildContext context, UkmMember member) async {
    final cubit = context.read<MembersCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Keluarkan anggota ${member.name}?'),
        content: Text(
          '${member.name} tidak bisa lagi melihat kegiatan ${group.name}. '
          'Untuk bergabung kembali, dia perlu mengajukan ulang dengan Kode '
          'UKM dan menunggu persetujuan Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorText),
            child: const Text('Keluarkan Anggota'),
          ),
        ],
      ),
    );
    if (confirmed != true || cubit.isClosed) return;

    final failure = await cubit.revoke(member);
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ?? '${member.name} sudah dikeluarkan dari UKM.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MembersCubit>();
    return BlocBuilder<MembersCubit, MembersState>(
      builder: (context, state) {
        final failure = state.failure;
        return RefreshIndicator(
          onRefresh: () => _refresh(context),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _GroupHeader(group: group, managed: managed),
              const SizedBox(height: AppSpacing.md),
              JoinCodeCard(
                // Kode dibaca ulang hanya saat UKM yang dikelola berganti.
                key: ValueKey('join-code-${group.id}'),
                groupId: group.id,
                groupName: group.name,
                repository: repository,
              ),
              const SizedBox(height: AppSpacing.lg),
              for (var i = 0; i < shortcuts.length; i += 2) ...[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _ShortcutCard(shortcuts[i], group: group),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _ShortcutCard(shortcuts[i + 1], group: group),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                state.status == GroupLoadStatus.loaded
                    ? 'Anggota (${state.members.length})'
                    : 'Anggota',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppTypography.sectionSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (state.status == GroupLoadStatus.loading)
                const AppLoadingView(
                  message: 'Memuat anggota...',
                  compact: true,
                )
              else if (failure != null && state.members.isEmpty)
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
                for (final member in state.members)
                  _MemberTile(
                    member: member,
                    isRevoking: state.revokingId == member.userId,
                    onRevoke: state.revokingId == null
                        ? () => _confirmRevoke(context, member)
                        : null,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group, required this.managed});

  final Ukm group;
  final List<Ukm> managed;

  @override
  Widget build(BuildContext context) {
    return GroupCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (managed.length > 1)
            DropdownButtonFormField<int>(
              initialValue: group.id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'UKM yang dikelola',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final option in managed)
                  DropdownMenuItem(
                    value: option.id,
                    child: Text(option.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (id) {
                if (id != null) context.read<GroupsCubit>().select(id);
              },
            )
          else
            Text(
              group.name,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: AppTypography.titleSize,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          RoleBadge(role: group.role),
        ],
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard(this.shortcut, {required this.group});

  final _Shortcut shortcut;
  final Ukm group;

  @override
  Widget build(BuildContext context) {
    final (label, icon, onOpen) = shortcut;
    final enabled = onOpen != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GroupCard(
        onTap: enabled ? () => onOpen(group) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: enabled ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              label,
              style: TextStyle(
                color: enabled
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!enabled)
              const Text(
                'Belum tersedia',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppTypography.captionSize,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.isRevoking,
    this.onRevoke,
  });
  final UkmMember member;
  final bool isRevoking;
  final VoidCallback? onRevoke;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: GroupCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(member.name, style: AppTypography.sectionTitle),
          if (accountIdentity(member.username, member.nim)
              case final identity?) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              identity,
              style: AppTypography.body.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: RoleBadge(role: member.role),
          ),
          if (member.canBeRevoked) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isRevoking ? null : onRevoke,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.errorText,
                ),
                icon: const Icon(Icons.person_remove_outlined, size: 18),
                label: Text(
                  isRevoking ? 'Mengeluarkan…' : 'Keluarkan Anggota',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
