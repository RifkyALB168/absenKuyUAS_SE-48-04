import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../../event/data/datasources/event_remote_data_source.dart';
import '../../../event/data/repositories/event_repository_impl.dart';
import '../../../event/domain/entities/event.dart';
import '../../../event/domain/repositories/event_repository.dart';
import '../../../event/presentation/pages/event_detail_page.dart';
import '../../../event/presentation/pages/kegiatan.dart';
import '../../domain/entities/ukm.dart';

/// Kegiatan UKM aktif di Beranda (IBN-01).
///
/// Dua bagian mengikuti desain Beranda: "Kegiatan Hari Ini" untuk kegiatan
/// yang jendela presensinya sedang terbuka, dan "Kegiatan Mendatang" untuk
/// kegiatan yang belum dimulai. Kartu membuka [EventDetailPage] yang sama
/// dengan tab Kegiatan; tidak ada tombol buat kegiatan di sini.
class BerandaEventsSection extends StatefulWidget {
  const BerandaEventsSection({
    super.key,
    required this.group,
    this.attendanceRepository,
    this.eventRepository,
    this.onReauthenticate,
  });

  final Ukm group;
  final AttendanceRepository? attendanceRepository;
  final EventRepository? eventRepository;
  final VoidCallback? onReauthenticate;

  @override
  State<BerandaEventsSection> createState() => _BerandaEventsSectionState();
}

class _BerandaEventsSectionState extends State<BerandaEventsSection> {
  static const int _maxUpcoming = 5;

  late final EventRepository _sessionRepository =
      EventRepositoryImpl.forSession();
  late Future<List<Event>> _events;

  EventRepository get _repository =>
      widget.eventRepository ?? _sessionRepository;

  Future<List<Event>> _load() =>
      _repository.getGroupEvents(widget.group.id.toString());

  @override
  void initState() {
    super.initState();
    _events = _load();
  }

  @override
  void didUpdateWidget(covariant BerandaEventsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.id != widget.group.id ||
        oldWidget.eventRepository != widget.eventRepository) {
      _events = _load();
    }
  }

  Future<void> _retry() async {
    final events = _load();
    setState(() {
      _events = events;
    });
    try {
      await events;
    } catch (_) {
      // FutureBuilder yang menampilkan kegagalan.
    }
  }

  Future<void> _openDetail(Event event) async {
    final group = widget.group;
    final repository = _repository;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EventDetailPage(
          kegiatan: Kegiatan.fromEvent(event, group.name),
          initialEvent: event,
          eventRepository: repository,
          groupName: group.name,
          isManaged: group.isManaged,
          attendanceRepository: widget.attendanceRepository,
          loadEvent: () => repository.getEventById(event.id),
          onReauthenticate: widget.onReauthenticate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Event>>(
      future: _events,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.lg),
            child: AppLoadingView(compact: true),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error!;
          final failure = error is EventRemoteFailure
              ? error.toAppFailure()
              : ErrorMapper.fromException(error);
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  failure.title,
                  style: const TextStyle(color: AppColors.errorText),
                ),
                TextButton(onPressed: _retry, child: const Text('Coba lagi')),
              ],
            ),
          );
        }
        final events = snapshot.data ?? const <Event>[];
        if (events.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.lg),
            child: Text(
              'Belum ada kegiatan di UKM ini.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }
        final now = DateTime.now();
        final active =
            events
                .where(
                  (e) =>
                      !now.isBefore(e.windowOpen) &&
                      now.isBefore(e.windowClose),
                )
                .toList()
              ..sort((a, b) => a.schedule.compareTo(b.schedule));
        final upcoming =
            events
                .where(
                  (e) => e.schedule.isAfter(now) || e.windowOpen.isAfter(now),
                )
                .where(
                  (e) =>
                      !(!now.isBefore(e.windowOpen) &&
                          now.isBefore(e.windowClose)),
                )
                .toList()
              ..sort((a, b) => a.schedule.compareTo(b.schedule));
        final shownUpcoming = upcoming.take(_maxUpcoming).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (active.isNotEmpty) ...[
              _SectionHeader(
                title: 'Kegiatan Hari Ini',
                badge: '${active.length} Kegiatan Aktif',
              ),
              const SizedBox(height: AppSpacing.sm),
              _ActiveEventCard(
                event: active.first,
                groupName: widget.group.name,
                now: now,
                onOpen: () => _openDetail(active.first),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
            if (shownUpcoming.isNotEmpty) ...[
              const _SectionHeader(title: 'Kegiatan Mendatang'),
              const SizedBox(height: AppSpacing.sm),
              for (final event in shownUpcoming)
                _UpcomingEventCard(
                  event: event,
                  groupName: widget.group.name,
                  now: now,
                  onTap: () => _openDetail(event),
                ),
            ],
            const SizedBox(height: AppSpacing.xs),
          ],
        );
      },
    );
  }
}

/// Waktu WIB (UTC+7) dari waktu server.
DateTime _wib(DateTime time) => time.toUtc().add(const Duration(hours: 7));

String _timeRangeWib(Event event) {
  final open = DateFormat('HH:mm').format(_wib(event.windowOpen));
  final close = DateFormat('HH:mm').format(_wib(event.windowClose));
  return '$open - $close WIB';
}

String _locationOf(Event event) {
  final address = event.address?.trim() ?? '';
  return address.isNotEmpty
      ? address
      : '${event.latitude.toStringAsFixed(5)}, '
            '${event.longitude.toStringAsFixed(5)}';
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.badge});

  final String title;
  final String? badge;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(title, style: AppTypography.sectionTitle),
      if (badge != null)
        AppStatusBadge(
          label: badge!,
          icon: Icons.play_circle_outline,
          color: AppColors.successText,
          background: AppColors.successTint,
        ),
    ],
  );
}

class _ActiveEventCard extends StatelessWidget {
  const _ActiveEventCard({
    required this.event,
    required this.groupName,
    required this.now,
    required this.onOpen,
  });

  final Event event;
  final String groupName;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final remaining = event.windowClose.difference(now).inMinutes;
    final minutes = remaining < 0 ? 0 : remaining;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            groupName.toUpperCase(),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: AppTypography.captionSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            event.title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: AppTypography.sectionSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _InfoRow(
                  icon: Icons.schedule_rounded,
                  color: AppColors.primary,
                  text:
                      '${_timeRangeWib(event)} (Tersisa $minutes menit '
                      'presensi)',
                ),
                const SizedBox(height: AppSpacing.sm),
                _InfoRow(
                  icon: Icons.place_outlined,
                  color: AppColors.textSecondary,
                  text: _locationOf(event),
                ),
                const SizedBox(height: AppSpacing.sm),
                _InfoRow(
                  icon: Icons.adjust_rounded,
                  color: AppColors.success,
                  text:
                      'Radius Presensi: ${event.radiusMeters} Meter '
                      '(Geofence Aktif)',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: 48,
            ),
            child: FilledButton(
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
              ),
              child: const Text(
                'Buka & Presensi Sekarang',
                style: TextStyle(
                  fontSize: AppTypography.bodySize,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Icon(icon, size: 16, color: color),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: AppTypography.captionSize,
          ),
        ),
      ),
    ],
  );
}

class _UpcomingEventCard extends StatelessWidget {
  const _UpcomingEventCard({
    required this.event,
    required this.groupName,
    required this.now,
    required this.onTap,
  });

  final Event event;
  final String groupName;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wib = _wib(event.schedule);
    final day = DateFormat('d').format(wib);
    final month = DateFormat('MMM').format(wib).toUpperCase();
    final started = !now.isBefore(event.windowOpen);
    final statusLabel = started ? 'Jadwal Terdaftar' : 'Belum Mulai';
    final statusFg = started ? AppColors.primary : AppColors.textSecondary;
    final statusBg = started ? AppColors.primaryTint : AppColors.background;
    final dateTime =
        '${DateFormat('dd MMM, HH:mm').format(_wib(event.windowOpen))} - '
        '${DateFormat('HH:mm').format(_wib(event.windowClose))} WIB';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(day, style: AppTypography.title),
                Text(month, style: AppTypography.label),
                AppStatusBadge(
                  label: statusLabel,
                  icon: Icons.schedule_outlined,
                  color: statusFg,
                  background: statusBg,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              groupName,
              style: AppTypography.caption.copyWith(color: AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(event.title, style: AppTypography.sectionTitle),
            const SizedBox(height: AppSpacing.md),
            _MetaLine(icon: Icons.schedule_rounded, text: dateTime),
            const SizedBox(height: AppSpacing.sm),
            _MetaLine(icon: Icons.place_outlined, text: _locationOf(event)),
          ],
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Icon(icon, size: 13, color: AppColors.textSecondary),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: AppTypography.captionSize,
          ),
        ),
      ),
    ],
  );
}
