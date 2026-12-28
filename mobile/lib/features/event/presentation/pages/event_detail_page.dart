import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../../../core/error/error.dart';
import '../../../../core/theme/app_colors.dart';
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
import 'event_form_page.dart';
import 'kegiatan.dart';
import '../widgets/geofence_map_preview.dart';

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
    final theme = Theme.of(context);
    final managedEvent = _event;
    final repository = widget.eventRepository;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(kegiatan.judul, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(kegiatan.kelompok),
        const SizedBox(height: 16),
        if (kegiatan.deskripsi case final description?
            when description.trim().isNotEmpty) ...[
          Text(description),
          const SizedBox(height: 16),
        ],
        Text(kegiatan.lokasi),
        const SizedBox(height: 8),
        if (event != null || managedEvent != null) ...[
          SizedBox(
            height: 200,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: GeofenceMapPreview(
                latitude: event?.latitude ?? managedEvent!.latitude,
                longitude: event?.longitude ?? managedEvent!.longitude,
                radiusMeter: event?.radiusMeters ?? managedEvent!.radiusMeters,
                centerLabel: kegiatan.lokasi,
                showTooltip: false,
                tileProvider: widget.mapTileProvider,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (event == null) ...[
          Text('${kegiatan.tanggal} · ${kegiatan.jam}'),
          const SizedBox(height: 8),
          Text(
            kegiatan.status == StatusKegiatan.dibatalkan
                ? 'Kegiatan dibatalkan. Presensi tidak tersedia.'
                : 'Jadwal dan titik presensi belum tersedia.',
          ),
        ] else ...[
          Text('Radius presensi ${event.radiusMeters} m'),
          Text('Jadwal presensi ${attendanceWindow(event)}'),
          if (event.isDemo) ...[
            const SizedBox(height: 8),
            const Text('Kegiatan demo. Hasil presensi tidak dikirim.'),
          ],
        ],
        const SizedBox(height: 24),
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
          if (event != null)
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
              label: const Text('Ajukan Izin / Sakit'),
            ),
        ],
        if (widget.isManaged &&
            repository != null &&
            managedEvent != null &&
            managedEvent.status == EventStatus.published) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _cancelling
                ? null
                : () => _ubah(managedEvent, repository),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Ubah Kegiatan'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _cancelling
                ? null
                : () => _batalkan(managedEvent, repository),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.errorText,
            ),
            icon: const Icon(Icons.event_busy_outlined),
            label: const Text('Batalkan Kegiatan'),
          ),
        ],
      ],
    );
  }
}
