import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../../event/domain/repositories/event_repository.dart';
import '../../../history/domain/repositories/history_repository.dart';
import '../../../history/presentation/widgets/activity_score_card.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/groups_cubit.dart';
import '../bloc/my_join_requests_cubit.dart';
import '../widgets/beranda_events_section.dart';
import '../widgets/group_card.dart';
import '../widgets/join_code_card.dart';
import 'join_group_page.dart';
import 'manage_group_page.dart';

/// Daftar UKM yang diikuti dan pemilihan UKM aktif (M2).
///
/// Membutuhkan [GroupsCubit] di atasnya supaya halaman lain dapat membaca UKM
/// aktif yang sama.
class MyGroupsPage extends StatefulWidget {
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

  @override
  State<MyGroupsPage> createState() => _MyGroupsPageState();
}

class _MyGroupsPageState extends State<MyGroupsPage> {
  late final _requests = MyJoinRequestsCubit(widget.repository)..load();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _requests.refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _requests.close();
    super.dispose();
  }

  Future<void> _openManage(BuildContext context, Ukm group) async {
    final cubit = context.read<GroupsCubit>();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ManageGroupPage(
          repository: widget.repository,
          initialGroupId: group.id,
          onReauthenticate: widget.onReauthenticate,
        ),
      ),
    );
    // Jumlah anggota atau hak akses bisa berubah selama halaman dibuka.
    if (!cubit.isClosed) await cubit.refresh();
  }

  Future<void> _openJoin(BuildContext context) async {
    final groups = context.read<GroupsCubit>();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => JoinGroupPage(
          repository: widget.repository,
          onReauthenticate: widget.onReauthenticate,
        ),
      ),
    );
    // Pengiriman yang terputus bisa saja sudah tercatat, dan Pengurus bisa
    // menyetujui selama halaman dibuka.
    await Future.wait([
      if (!_requests.isClosed) _requests.refresh(),
      if (!groups.isClosed) groups.refresh(),
    ]);
  }

  /// Persetujuan Pengurus terlihat setelah daftar UKM dan status permintaan
  /// dibaca ulang bersamaan.
  Future<void> _refreshAll(BuildContext context) =>
      Future.wait([context.read<GroupsCubit>().refresh(), _requests.refresh()]);

  @override
  Widget build(BuildContext context) =>
      BlocProvider.value(value: _requests, child: _buildPage(context));

  Widget _buildPage(BuildContext context) {
    final cubit = context.read<GroupsCubit>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('UKM Saya'),
        actions: [
          IconButton(
            onPressed: () => _openJoin(context),
            tooltip: 'Gabung UKM dengan kode',
            icon: const Icon(Icons.group_add_outlined),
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
                onReauthenticate: widget.onReauthenticate,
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
                    onRefresh: () => _refreshAll(context),
                    child: state.groups.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            children: [
                              const _JoinRequestsSection(),
                              AppStateView.empty(
                                icon: Icons.groups_outlined,
                                title: 'Belum Bergabung ke UKM',
                                message:
                                    'Minta Kode UKM ke Pengurus, lalu kirim '
                                    'permintaan bergabung. Kegiatan muncul '
                                    'setelah Pengurus menyetujui.',
                                actionLabel: 'Gabung UKM',
                                onAction: () => _openJoin(context),
                                physics: const NeverScrollableScrollPhysics(),
                              ),
                            ],
                          )
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            children: [
                              const _JoinRequestsSection(),
                              if (state.active != null &&
                                  widget.historyRepository != null)
                                ActivityScoreCard(
                                  groupId: state.active!.id,
                                  groupName: state.active!.name,
                                  repository: widget.historyRepository!,
                                  onReauthenticate: widget.onReauthenticate,
                                ),
                              if (state.active != null)
                                BerandaEventsSection(
                                  group: state.active!,
                                  attendanceRepository:
                                      widget.attendanceRepository,
                                  eventRepository: widget.eventRepository,
                                  onReauthenticate: widget.onReauthenticate,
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

/// Permintaan bergabung yang belum menjadi keanggotaan aktif (KHA-02).
class _JoinRequestsSection extends StatelessWidget {
  const _JoinRequestsSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyJoinRequestsCubit, MyJoinRequestsState>(
      builder: (context, state) {
        final open = state.open;
        if (open.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: GroupCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Permintaan Bergabung',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  state.hasPending
                      ? 'Akses UKM terbuka setelah Pengurus menyetujui. '
                            'Tarik ke bawah untuk memeriksa lagi.'
                      : 'Anda dapat mengajukan ulang dengan Kode UKM.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                for (final request in open) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          request.groupName,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      JoinRequestStatusBadge(status: request.status),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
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
