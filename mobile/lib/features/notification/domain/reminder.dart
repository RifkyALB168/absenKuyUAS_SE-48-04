import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import '../../recap/domain/recap.dart';

/// Jarak pengingat sebelum jendela presensi dibuka. Pengingat kedua juga
/// menjangkau kegiatan yang dibuat mendadak.
///
/// Tanpa izin alarm tepat waktu, Android dapat menunda alarm sampai satu jam.
/// Jarak satu jam menjaga pengingat pertama tidak muncul setelah presensi
/// dibuka.
const reminderOffsets = [Duration(hours: 1), Duration.zero];

/// Android membatasi jumlah alarm per aplikasi; kegiatan terdekat didahulukan.
const maxReminders = 100;

class Reminder extends Equatable {
  const Reminder({
    required this.id,
    required this.groupId,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final int groupId;
  final DateTime at;
  final String title;
  final String body;

  /// Disimpan bersama alarm untuk mengenali UKM dan perubahan jadwal.
  String get payload => '$groupId|${at.millisecondsSinceEpoch}|$title|$body';

  static int? groupIdOf(String? payload) =>
      int.tryParse(payload?.split('|').first ?? '');

  @override
  List<Object?> get props => [id, groupId, at, title, body];
}

/// Pengingat yang waktunya belum lewat, terdekat lebih dulu.
List<Reminder> buildReminders(
  Map<int, List<RecapEvent>> eventsByGroup,
  DateTime now,
) {
  final reminders = <Reminder>[];
  for (final MapEntry(key: groupId, value: events) in eventsByGroup.entries) {
    for (final event in events) {
      final eventId = int.parse(event.id);
      final opens = event.windowOpen.toLocal();
      final closes = event.windowClose.toLocal();
      for (final (index, offset) in reminderOffsets.indexed) {
        final at = event.windowOpen.subtract(offset);
        if (!at.isAfter(now)) continue;
        reminders.add(
          Reminder(
            // ID tetap per kegiatan, jadi jadwal baru menimpa yang lama.
            id: eventId * reminderOffsets.length + index,
            groupId: groupId,
            at: at,
            title: event.title,
            // Memakai jam, bukan hitung mundur, karena Android bisa menunda
            // notifikasi terjadwal.
            body: offset == Duration.zero
                ? 'Presensi sudah dibuka sampai ${_time.format(closes)}.'
                : 'Presensi dibuka ${_day.format(opens)} pukul '
                      '${_time.format(opens)}–${_time.format(closes)}.',
          ),
        );
      }
    }
  }
  reminders.sort((a, b) => a.at.compareTo(b.at));
  return reminders.take(maxReminders).toList();
}

final _day = DateFormat('dd/MM');
final _time = DateFormat('HH:mm');
