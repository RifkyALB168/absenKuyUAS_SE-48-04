import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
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
            .scale(46)
            .clamp(kToolbarHeight, 108.0),
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Riwayat Kehadiran',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Rekap presensi & izin Anda',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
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

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showOfflineBanner) AppOfflineBanner(onRetry: cubit.refresh),
                SemesterOverviewCard(
                  hadirCount: state.hadirCount,
                  izinCount: state.izinCount,
                  ditolakCount: state.ditolakCount,
                  attendanceRate: state.attendanceRate,
                ),
                FilterChipsRow(
                  selectedFilter: state.selectedFilter,
                  totalCount: state.totalCount,
                  hadirCount: state.hadirCount,
                  izinCount: state.izinCount,
                  ditolakCount: state.ditolakCount,
                  onSelected: cubit.selectFilter,
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: cubit.refresh,
                    child: filteredItems.isEmpty
                        ? AppStateView.empty(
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
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: filteredItems.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) => HistoryCard(
                              data: filteredItems[index],
                              authToken: authToken,
                              authTokenLoader: authTokenLoader,
                              repository: repository,
                              onReauthenticate: onReauthenticate,
                            ),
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
