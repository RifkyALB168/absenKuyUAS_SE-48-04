import 'package:flutter/material.dart';

import '../../../../core/error/error.dart';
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
import 'kegiatan.dart';

class EventDetailPage extends StatefulWidget {
  const EventDetailPage({
    super.key,
    required this.kegiatan,
    this.attendanceRepository,
    this.locate,
    this.loadDetail,
    this.onReauthenticate,
    this.leaveRepository = const LeaveRemoteDataSource(),
  });

  final Kegiatan kegiatan;
  final AttendanceRepository? attendanceRepository;
  final Future<AttendancePosition> Function()? locate;
  final Future<Kegiatan> Function()? loadDetail;
  final VoidCallback? onReauthenticate;
  final LeaveRepository leaveRepository;

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  bool _checking = false;
  late Future<Kegiatan>? _detail = widget.loadDetail?.call();

  void _retryDetail() {
    setState(() {
      _detail = widget.loadDetail?.call();
    });
  }

  Future<void> _attend(AttendanceEvent event) async {
    if (_checking) return;
    setState(() => _checking = true);
    final locate = widget.locate ?? const AttendanceLocation().read;
    try {
      final check = await AttendanceCheck.run(event, locate);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PresensiSelfiePage(
            event: event,
            check: check,
            locate: locate,
            attendanceRepository: widget.attendanceRepository,
            onReauthenticate: widget.onReauthenticate,
          ),
        ),
      );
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
        FilledButton.icon(
          onPressed: event == null || _checking ? null : () => _attend(event),
          icon: const Icon(Icons.how_to_reg_outlined),
          label: Text(_checking ? 'Memeriksa lokasi…' : 'Hadir'),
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
    );
  }
}
