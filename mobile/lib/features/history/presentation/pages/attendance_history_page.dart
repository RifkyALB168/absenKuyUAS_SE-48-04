import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/usecases/get_my_history.dart';
import '../bloc/history_cubit.dart';
import '../bloc/history_state.dart';
import '../widgets/filter_chips_row.dart';
import '../widgets/history_card.dart';
import '../widgets/semester_overview_card.dart';

class AttendanceHistoryPage extends StatelessWidget {
  const AttendanceHistoryPage({
    super.key,
    this.repository,
    this.authToken,
  });

  final HistoryRepository? repository;
  final String? authToken;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<HistoryCubit>(
      create: (_) => HistoryCubit(
        GetMyHistory(repository ?? const _DummyHistoryRepository()),
      )..loadHistory(),
      child: _AttendanceHistoryView(authToken: authToken),
    );
  }
}

class _AttendanceHistoryView extends StatelessWidget {
  const _AttendanceHistoryView({this.authToken});

  final String? authToken;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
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
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Rekap presensi & izin Anda',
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
              current.errorMessage != previous.errorMessage,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.errorMessage ?? 'Gagal menyegarkan riwayat kehadiran.',
                ),
              ),
            );
          },
          builder: (context, state) {
            if (state.status == HistoryLoadStatus.initial ||
                state.status == HistoryLoadStatus.loading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (state.status == HistoryLoadStatus.error &&
                state.items.isEmpty) {
              return _ErrorView(
                message:
                    state.errorMessage ??
                    'Gagal memuat riwayat kehadiran. Silakan coba lagi.',
                onRetry: () => context.read<HistoryCubit>().loadHistory(),
              );
            }

            final cubit = context.read<HistoryCubit>();
            final filteredItems = state.filteredItems;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                        ? _EmptyView(
                            isFiltered: state.items.isNotEmpty,
                            onResetFilter: () =>
                                cubit.selectFilter(HistoryFilter.semua),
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

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.isFiltered, required this.onResetFilter});

  final bool isFiltered;
  final VoidCallback onResetFilter;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      children: [
        const Icon(
          Icons.history_toggle_off_rounded,
          size: 56,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 12),
        Text(
          isFiltered
              ? 'Tidak ada riwayat pada kategori ini'
              : 'Belum ada riwayat kehadiran',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isFiltered
              ? 'Coba pilih kategori lain atau tampilkan semua riwayat.'
              : 'Catatan presensi dan pengajuan izin Anda akan tampil di sini.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        if (isFiltered) ...[
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton(
              onPressed: onResetFilter,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                minimumSize: const Size(160, AppTheme.minTouchTarget),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
              child: const Text('Tampilkan Semua'),
            ),
          ),
        ],
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: AppColors.error,
            ),
            const SizedBox(height: 12),
            const Text(
              'Gagal Memuat Riwayat',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.surface,
                minimumSize: const Size(160, AppTheme.minTouchTarget),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

// ponytail: fallback dummy lokal sebelum HistoryRepositoryImpl (Step 6) disambungkan ke API.
class _DummyHistoryRepository implements HistoryRepository {
  const _DummyHistoryRepository();

  @override
  Future<List<AttendanceHistoryItem>> getMyHistory({
    HistoryFilter? filter,
  }) async {
    if (filter == null) return dummyHistoryItems;
    return dummyHistoryItems
        .where((item) => filter.matches(item.status))
        .toList();
  }

  @override
  Future<AttendanceHistoryDetail> getHistoryDetail(String id) async {
    return dummyHistoryItems.firstWhere((item) => item.id == id);
  }
}
