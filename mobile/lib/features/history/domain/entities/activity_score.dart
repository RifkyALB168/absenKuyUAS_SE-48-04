import 'package:equatable/equatable.dart';

/// Ringkasan skor keaktifan (S3, DAN-04) yang selaras dengan populasi rekap M7.
class ActivityScore extends Equatable {
  const ActivityScore({
    this.groupId,
    required this.eligibleEvents,
    required this.countedEvents,
    required this.hadir,
    required this.izinDisetujui,
    required this.izinPending,
    required this.izinDitolak,
    required this.ditolak,
    required this.tidakHadir,
    required this.scorePercent,
  });

  final int? groupId;
  final int eligibleEvents;
  final int countedEvents;
  final int hadir;
  final int izinDisetujui;
  final int izinPending;
  final int izinDitolak;
  final int ditolak;
  final int tidakHadir;

  /// Null saat belum ada kegiatan yang dapat dihitung (`countedEvents == 0`).
  final double? scorePercent;

  bool get isEmpty => countedEvents == 0 || scorePercent == null;

  @override
  List<Object?> get props => [
    groupId,
    eligibleEvents,
    countedEvents,
    hadir,
    izinDisetujui,
    izinPending,
    izinDitolak,
    ditolak,
    tidakHadir,
    scorePercent,
  ];
}
