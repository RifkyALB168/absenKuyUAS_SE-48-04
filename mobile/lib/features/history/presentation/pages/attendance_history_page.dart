import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/datasources/history_remote_datasource.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../bloc/history_cubit.dart';
import '../bloc/history_state.dart';
import '../widgets/filter_chips_row.dart';
import '../widgets/history_card.dart';
import '../widgets/semester_overview_card.dart';

class AttendanceHistoryPage extends StatelessWidget {
  const AttendanceHistoryPage({
    super.key,
    this.repository,
    this.cubit,
    this.authToken,
    this.authTokenLoader,
    this.onReauthenticate,
  });

  final HistoryRepository? repository;
  final HistoryCubit? cubit;
  final String? authToken;
  final Future<String?> Function()? authTokenLoader;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) {
    final effectiveRepository =
        repository ?? (cubit == null ? const DummyHistoryRepository() : null);
    final view = _AttendanceHistoryView(
      repository: effectiveRepository,
      authToken: authToken,
      authTokenLoader: authTokenLoader,
      onReauthenticate: onReauthenticate,
    );
    final externalCubit = cubit;
    if (externalCubit != null) {
      return BlocProvider<HistoryCubit>.value(
        value: externalCubit,
        child: view,
      );
    }
    return BlocProvider<HistoryCubit>(
      create: (_) => HistoryCubit(effectiveRepository!)..loadHistory(),
      child: view,
    );
  }
}

class _AttendanceHistoryView extends StatelessWidget {
  const _AttendanceHistoryView({
    this.repository,
    this.authToken,
    this.authTokenLoader,
    this.onReauthenticate,
  });

  final HistoryRepository? repository;
  final String? authToken;
  final Future<String?> Function()? authTokenLoader;
  final VoidCallback? onReauthenticate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        toolbarHeight: MediaQuery.textScalerOf(context)
            .scale(kToolbarHeight)
            .clamp(kToolbarHeight, 160.0),
        title: const Text('Riwayat Kehadiran'),
      ),
      body: SafeArea(
        child: BlocConsumer<HistoryCubit, HistoryState>(
          listenWhen: (previous, current) =>
              current.status == HistoryLoadStatus.error &&
              current.items.isNotEmpty &&
              current.failure != null &&
              !current.failure!.isOffline &&
              !current.failure!.isUnauthorized &&
              current.failure != previous.failure,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.failure?.message ??
                      'Gagal menyegarkan riwayat kehadiran.',
                ),
              ),
            );
          },
          builder: (context, state) {
            if (state.status == HistoryLoadStatus.initial ||
                state.status == HistoryLoadStatus.loading) {
              return const AppLoadingView(
                message: 'Memuat riwayat kehadiran...',
              );
            }

            final failure = state.failure;
            if (state.status == HistoryLoadStatus.error &&
                failure != null &&
                (state.items.isEmpty || failure.isUnauthorized)) {
              return AppErrorView(
                failure: failure,
                onRetry: () => context.read<HistoryCubit>().loadHistory(),
                onReauthenticate: onReauthenticate,
              );
            }

            final cubit = context.read<HistoryCubit>();
            final filteredItems = state.filteredItems;
            final showOfflineBanner =
                state.status == HistoryLoadStatus.error &&
                (failure?.isOffline ?? false);

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: cubit.refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (showOfflineBanner)
                    SliverToBoxAdapter(
                      child: AppOfflineBanner(onRetry: cubit.refresh),
                    ),
                  SliverToBoxAdapter(
                    child: SemesterOverviewCard(
                      hadirCount: state.hadirCount,
                      izinCount: state.izinCount,
                      ditolakCount: state.ditolakCount,
                      attendanceRate: state.attendanceRate,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: FilterChipsRow(
                      selectedFilter: state.selectedFilter,
                      totalCount: state.totalCount,
                      hadirCount: state.hadirCount,
                      izinCount: state.izinCount,
                      ditolakCount: state.ditolakCount,
                      onSelected: cubit.selectFilter,
                    ),
                  ),
                  if (filteredItems.isEmpty)
                    SliverToBoxAdapter(
                      child: AppStateView.empty(
                        icon: Icons.history_toggle_off_rounded,
                        title: state.items.isNotEmpty
                            ? 'Tidak ada riwayat pada kategori ini'
                            : 'Belum ada riwayat kehadiran',
                        message: state.items.isNotEmpty
                            ? 'Coba pilih kategori lain atau tampilkan semua riwayat.'
                            : 'Catatan presensi dan pengajuan izin Anda akan tampil di sini.',
                        actionLabel: state.items.isNotEmpty
                            ? 'Tampilkan Semua'
                            : null,
                        onAction: state.items.isNotEmpty
                            ? () => cubit.selectFilter(HistoryFilter.semua)
                            : null,
                        physics: const NeverScrollableScrollPhysics(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          if (index.isOdd)
                            return const SizedBox(height: AppSpacing.md);
                          return HistoryCard(
                            data: filteredItems[index ~/ 2],
                            authToken: authToken,
                            authTokenLoader: authTokenLoader,
                            repository: repository,
                            onReauthenticate: onReauthenticate,
                          );
                        }, childCount: filteredItems.length * 2 - 1),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
