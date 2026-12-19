import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/entities/ukm.dart';
import '../../domain/repositories/group_repository.dart';
import '../bloc/groups_cubit.dart';
import '../widgets/group_card.dart';
import 'manage_group_page.dart';

/// Daftar UKM yang diikuti dan pemilihan UKM aktif (M2).
///
/// Membutuhkan [GroupsCubit] di atasnya supaya halaman lain dapat membaca UKM
/// aktif yang sama.
class MyGroupsPage extends StatelessWidget {
  const MyGroupsPage({
    super.key,
    required this.repository,
    this.onReauthenticate,
  });

  final GroupRepository repository;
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

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GroupsCubit>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('UKM Saya')),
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
                                'akun Anda, lalu buka tautannya.',
                            actionLabel: 'Periksa Lagi',
                            onAction: cubit.load,
                          )
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            children: [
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
