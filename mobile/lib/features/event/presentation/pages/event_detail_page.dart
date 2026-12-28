import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/device_time_zone.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../attendance/data/datasources/attendance_location.dart';
import '../../../attendance/domain/attendance_check.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../../attendance/presentation/pages/presensi_selfie_page.dart';
import '../../../attendance/presentation/widgets/ajukan_izin_bottom_sheet.dart';
import '../../../attendance/presentation/widgets/attendance_issue_dialog.dart';
import '../../../leave/data/leave_remote_datasource.dart';
import '../../../leave/domain/leave.dart';
import '../../data/datasources/event_remote_data_source.dart';
import '../../domain/entities/event.dart';
import '../../domain/repositories/event_repository.dart';
import '../widgets/geofence_map_preview.dart';
import 'event_form_page.dart';
import 'kegiatan.dart';

class EventDetailPage extends StatefulWidget {
  const EventDetailPage({
    super.key,
    required this.kegiatan,
    this.initialEvent,
    this.eventRepository,
    this.groupName,
    this.isManaged = false,
    this.attendanceRepository,
    this.locate,
    this.loadDetail,
    this.loadEvent,
    this.onReauthenticate,
    this.leaveRepository = const LeaveRemoteDataSource(),
    this.mapTileProvider,
  });

  final Kegiatan kegiatan;
  final Event? initialEvent;
  final EventRepository? eventRepository;
  final String? groupName;
  final bool isManaged;
  final AttendanceRepository? attendanceRepository;
  final Future<AttendancePosition> Function()? locate;
  final Future<Kegiatan> Function()? loadDetail;
  final Future<Event> Function()? loadEvent;
  final VoidCallback? onReauthenticate;
  final LeaveRepository leaveRepository;

  /// Penyedia tile peta untuk test (tanpa jaringan); null memakai bawaan.
  final TileProvider? mapTileProvider;

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  bool _checking = false;
  bool _cancelling = false;
  bool _attendanceRecorded = false;
  late Event? _event = widget.initialEvent;
  late Future<Kegiatan>? _detail = _loadDetail();

  Future<Kegiatan>? _loadDetail() {
    final loadEvent = widget.loadEvent;
    if (loadEvent != null) return _loadEventDetail(loadEvent);
    return widget.loadDetail?.call();
  }

  Future<Kegiatan> _loadEventDetail(Future<Event> Function() loadEvent) async {
    final event = await loadEvent();
    _event = event;
    return Kegiatan.fromEvent(
      event,
      widget.groupName ?? widget.kegiatan.kelompok,
    );
  }

  void _retryDetail() {
    setState(() {
      _detail = _loadDetail();
    });
  }

  void _applyEvent(Event event) {
    setState(() {
      _event = event;
      _detail = Future<Kegiatan>.value(
        Kegiatan.fromEvent(event, widget.groupName ?? widget.kegiatan.kelompok),
      );
    });
  }

  Future<void> _ubah(Event event, EventRepository repository) async {
    final updated = await Navigator.of(context).push<Event>(
      MaterialPageRoute<Event>(
        builder: (_) => EventFormPage(
          repository: repository,
          initialEvent: event,
          groupId: event.groupId,
          groupName: widget.groupName ?? widget.kegiatan.kelompok,
          mapTileProvider: widget.mapTileProvider,
        ),
      ),
    );
    if (!mounted || updated == null) return;
    _applyEvent(updated);
  }

  Future<void> _batalkan(Event event, EventRepository repository) async {
    if (_cancelling) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Batalkan kegiatan ini?'),
        content: const Text(
          'Presensi tidak tersedia setelah kegiatan dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Tidak'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorText),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      final updated = await repository.updateEvent(
        event.copyWith(status: EventStatus.cancelled),
      );
      if (!mounted) return;
      _applyEvent(updated);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _attend(AttendanceEvent event) async {
    if (widget.isManaged || _checking || _attendanceRecorded) return;
    setState(() => _checking = true);
    final locate = widget.locate ?? const AttendanceLocation().read;
    try {
      final check = await AttendanceCheck.run(event, locate);
      if (!mounted) return;
      final recorded = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => PresensiSelfiePage(
            event: event,
            check: check,
            locate: locate,
            attendanceRepository: widget.attendanceRepository,
            onReauthenticate: widget.onReauthenticate,
          ),
        ),
      );
      if (mounted && recorded == true) {
        setState(() => _attendanceRecorded = true);
      }
    } on AttendanceBlocked catch (error) {
      if (mounted) await showAttendanceIssue(context, event, error);
    } catch (_) {
      if (mounted) {
        await showAttendanceIssue(
          context,
          event,
          const AttendanceBlocked(AttendanceIssue.locationUnavailable),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Kegiatan')),
    body: SafeArea(
      child: _detail == null
          ? _buildDetails(context, widget.kegiatan)
          : FutureBuilder<Kegiatan>(
              future: _detail,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const AppLoadingView(
                    message: 'Memuat detail kegiatan...',
                  );
                }
                if (snapshot.hasError) {
                  final error = snapshot.error!;
                  final failure = error is EventRemoteFailure
                      ? error.toAppFailure()
                      : ErrorMapper.fromException(error);
                  return AppErrorView(
                    failure: failure,
                    onRetry: _retryDetail,
                    onReauthenticate: widget.onReauthenticate,
                  );
                }
                return _buildDetails(context, snapshot.data!);
              },
            ),
    ),
  );

  Widget _buildDetails(BuildContext context, Kegiatan kegiatan) {
    final event = kegiatan.presensi;
    final managedEvent = _event;
    final repository = widget.eventRepository;
    final open = event?.opensAt ?? managedEvent?.windowOpen;
    final close = event?.closesAt ?? managedEvent?.windowClose;
    String format(DateTime value) =>
        DateFormat('dd/MM/yyyy • HH:mm').format(value.toLocal());
    final (status, foreground, background, icon) = switch (kegiatan.status) {
      StatusKegiatan.berlangsung => (
        'Berlangsung',
        AppColors.successText,
        AppColors.successTint,
        Icons.play_circle_outline,
      ),
      StatusKegiatan.dijadwalkan => (
        'Dijadwalkan',
        AppColors.primary,
        AppColors.primaryTint,
        Icons.event_outlined,
      ),
      StatusKegiatan.ditutup => (
        'Ditutup',
        AppColors.textSecondary,
        AppColors.background,
        Icons.lock_outline,
      ),
      StatusKegiatan.dibatalkan => (
        'Dibatalkan',
        AppColors.errorText,
        AppColors.errorTint,
        Icons.cancel_outlined,
      ),
    };
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kegiatan.kelompok,
                style: AppTypography.label.copyWith(color: AppColors.primary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(kegiatan.judul, style: AppTypography.headline),
              const SizedBox(height: AppSpacing.md),
              AppStatusBadge(
                label: status,
                color: foreground,
                background: background,
                icon: icon,
              ),
            ],
          ),
        ),
        if (kegiatan.deskripsi case final description?
            when description.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _DetailSection(
            icon: Icons.notes_outlined,
            title: 'Tentang kegiatan',
            child: Text(description, style: AppTypography.body),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        _DetailSection(
          icon: Icons.schedule_outlined,
          title: 'Jadwal kegiatan',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              _InfoLine(
                label: 'Mulai',
                value: managedEvent != null
                    ? format(managedEvent.schedule)
                    : kegiatan.tanggal + ' • ' + kegiatan.jam,
              ),
              if (managedEvent?.endsAt case final end?)
                _InfoLine(label: 'Selesai', value: format(end)),
              Text(
                'Zona waktu perangkat: ' + deviceTimeZone(DateTime.now()),
                style: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _DetailSection(
          icon: Icons.place_outlined,
          title: 'Lokasi kegiatan',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              Text(kegiatan.lokasi, style: AppTypography.body),
              if (event != null || managedEvent != null)
                SizedBox(
                  height: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GeofenceMapPreview(
                      latitude: event?.latitude ?? managedEvent!.latitude,
                      longitude: event?.longitude ?? managedEvent!.longitude,
                      radiusMeter:
                          event?.radiusMeters ?? managedEvent!.radiusMeters,
                      centerLabel: kegiatan.lokasi,
                      showTooltip: false,
                      tileProvider: widget.mapTileProvider,
                    ),
                  ),
                ),
              Text(
                'Radius presensi ' +
                    (event?.radiusMeters ??
                            managedEvent?.radiusMeters ??
                            kegiatan.radiusMeter)
                        .toString() +
                    ' m',
                style: AppTypography.label,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _DetailSection(
          icon: Icons.fact_check_outlined,
          title: 'Ketentuan presensi',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              if (open != null && close != null) ...[
                _InfoLine(label: 'Presensi dibuka', value: format(open)),
                _InfoLine(label: 'Presensi ditutup', value: format(close)),
              ],
              if (event == null)
                Text(
                  kegiatan.status == StatusKegiatan.dibatalkan
                      ? 'Kegiatan dibatalkan. Presensi tidak tersedia.'
                      : 'Jadwal dan titik presensi belum tersedia.',
                )
              else
                Text(
                  widget.isManaged
                      ? 'Anggota melakukan presensi di dalam radius dan waktu yang ditentukan, dengan foto selfie.'
                      : 'Berada di dalam radius dan waktu presensi, lalu ambil foto selfie. Data diperiksa kembali saat dikirim.',
                ),
              if (event?.isDemo == true)
                const Text('Kegiatan demo. Hasil presensi tidak dikirim.'),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (!widget.isManaged) ...[
          FilledButton.icon(
            onPressed: event == null || _checking || _attendanceRecorded
                ? null
                : () => _attend(event),
            icon: const Icon(Icons.how_to_reg_outlined),
            label: Text(
              _attendanceRecorded
                  ? 'Presensi tercatat'
                  : _checking
                  ? 'Memeriksa lokasi…'
                  : 'Hadir',
            ),
          ),
          if (event != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _checking
                  ? null
                  : () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => AjukanIzinBottomSheet(
                        event: event,
                        repository: widget.leaveRepository,
                      ),
                    ),
              icon: const Icon(Icons.assignment_turned_in_outlined),
              label: const Text(
                'Ajukan Izin / Sakit',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
        if (widget.isManaged &&
            repository != null &&
            managedEvent != null &&
            managedEvent.status == EventStatus.published) ...[
          FilledButton.icon(
            onPressed: _cancelling
                ? null
                : () => _ubah(managedEvent, repository),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Ubah Kegiatan'),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _cancelling
                ? null
                : () => _batalkan(managedEvent, repository),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.errorText,
              side: const BorderSide(color: AppColors.errorText),
            ),
            icon: const Icon(Icons.event_busy_outlined),
            label: const Text('Batalkan Kegiatan', textAlign: TextAlign.center),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.icon,
    required this.title,
    required this.child,
  });
  final IconData icon;
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(title, style: AppTypography.sectionTitle)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        child,
      ],
    ),
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(value, style: AppTypography.label),
    ],
  );
}
