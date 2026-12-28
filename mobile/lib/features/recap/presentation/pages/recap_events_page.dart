import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../group/domain/entities/ukm.dart';
import '../../../group/presentation/widgets/group_card.dart';
import '../../domain/recap.dart';
import '../../domain/recap_repository.dart';
import '../bloc/load_cubit.dart';
import '../widgets/load_view.dart';
import 'recap_page.dart';

/// Memilih kegiatan UKM yang akan dilihat rekapnya (M7).
class RecapEventsPage extends StatelessWidget {
  const RecapEventsPage({
    super.key,
    required this.group,
    required this.repository,
    this.onReauthenticate,
  });

  final Ukm group;
  final RecapRepository repository;
  final VoidCallback? onReauthenticate;

  void _open(BuildContext context, RecapEvent event) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RecapPage(
          eventId: event.id,
          repository: repository,
          onReauthenticate: onReauthenticate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<LoadCubit<List<RecapEvent>>>(
      create: (_) => LoadCubit(() => repository.getEvents(group.id))..load(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Rekap Kegiatan')),
        body: SafeArea(
          child: LoadView<List<RecapEvent>>(
            loadingMessage: 'Memuat kegiatan...',
            onReauthenticate: onReauthenticate,
            builder: (context, events) => events.isEmpty
                ? AppStateView.empty(
                    icon: Icons.event_busy_outlined,
                    title: 'Belum Ada Kegiatan',
                    message:
                        'Rekap tersedia setelah ${group.name} membuat kegiatan.',
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: events.length,
                    itemBuilder: (context, index) => _EventTile(
                      event: events[index],
                      onTap: () => _open(context, events[index]),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.onTap});

  final RecapEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final (label, color, background) = now.isBefore(event.windowOpen)
        ? ('Akan datang', AppColors.primary, AppColors.primaryTint)
        : now.isBefore(event.windowClose)
        ? ('Presensi dibuka', AppColors.successText, AppColors.successTint)
        : ('Selesai', AppColors.textSecondary, AppColors.background);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        button: true,
        child: GroupCard(
          onTap: onTap,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      formatWindow(event),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: AppTypography.bodySize,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    StatusBadge(
                      label: label,
                      color: color,
                      background: background,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Jendela presensi dalam waktu perangkat.
String formatWindow(RecapEvent event) {
  final open = event.windowOpen.toLocal();
  final close = event.windowClose.toLocal();
  final full = DateFormat('dd/MM/yyyy HH:mm');
  final end = DateUtils.isSameDay(open, close) ? DateFormat('HH:mm') : full;
  return '${full.format(open)} – ${end.format(close)}';
}
