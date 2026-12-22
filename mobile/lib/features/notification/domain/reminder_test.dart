import 'package:absen_kuy/features/notification/domain/reminder.dart';
import 'package:absen_kuy/features/recap/domain/recap.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

RecapEvent event({
  String id = '41',
  String title = 'Rapat Pleno',
  required DateTime windowOpen,
  required DateTime windowClose,
}) {
  return RecapEvent(
    id: id,
    title: title,
    windowOpen: windowOpen,
    windowClose: windowClose,
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 22, 8);

  test('kegiatan mendatang menghasilkan dua pengingat dengan id stabil', () {
    final open = now.add(const Duration(hours: 4));
    final reminders = buildReminders({
      7: [
        event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
      ],
    }, now);

    expect(reminders.length, 2);
    expect(
      reminders.map((reminder) => reminder.id).toSet(),
      {41 * reminderOffsets.length, 41 * reminderOffsets.length + 1},
    );
    expect(reminders.map((reminder) => reminder.id).toSet(), {82, 83});
  });

  test('membangun ulang dari kegiatan yang sama memberi id yang sama', () {
    final open = now.add(const Duration(hours: 4));
    final events = {
      7: [
        event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
      ],
    };

    final first = buildReminders(events, now);
    final second = buildReminders(events, now);

    expect(
      second.map((reminder) => reminder.id).toList(),
      first.map((reminder) => reminder.id).toList(),
    );
  });

  test('pengingat yang sudah lewat dilewati', () {
    final open = now.add(const Duration(minutes: 30));
    final reminders = buildReminders({
      7: [
        event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
      ],
    }, now);

    expect(reminders.map((reminder) => reminder.id), [83]);

    final past = now.subtract(const Duration(hours: 1));
    final none = buildReminders({
      7: [
        event(
          windowOpen: past,
          windowClose: past.add(const Duration(hours: 2)),
        ),
      ],
    }, now);
    expect(none, isEmpty);
  });

  test('jadwal berubah memakai id sama dengan waktu dan payload baru', () {
    final openA = now.add(const Duration(hours: 4));
    final openB = now.add(const Duration(hours: 6));
    final eventsA = {
      7: [
        event(
          windowOpen: openA,
          windowClose: openA.add(const Duration(hours: 2)),
        ),
      ],
    };
    final eventsB = {
      7: [
        event(
          windowOpen: openB,
          windowClose: openB.add(const Duration(hours: 2)),
        ),
      ],
    };

    final first = buildReminders(eventsA, now);
    final second = buildReminders(eventsB, now);

    expect(
      second.map((reminder) => reminder.id).toSet(),
      first.map((reminder) => reminder.id).toSet(),
    );
    for (final id in first.map((reminder) => reminder.id)) {
      final before = first.firstWhere((reminder) => reminder.id == id);
      final after = second.firstWhere((reminder) => reminder.id == id);
      expect(after.at, isNot(before.at));
      expect(after.payload, isNot(before.payload));
    }
  });

  test('hasil diurutkan berdasarkan waktu, terdekat lebih dulu', () {
    final later = now.add(const Duration(hours: 8));
    final sooner = now.add(const Duration(hours: 3));
    final reminders = buildReminders({
      7: [
        event(
          windowOpen: later,
          windowClose: later.add(const Duration(hours: 2)),
        ),
        event(
          id: '42',
          windowOpen: sooner,
          windowClose: sooner.add(const Duration(hours: 2)),
        ),
      ],
    }, now);

    for (var i = 1; i < reminders.length; i++) {
      expect(
        reminders[i].at.isBefore(reminders[i - 1].at),
        isFalse,
      );
    }
    expect(reminders.first.id, 42 * reminderOffsets.length);
  });

  test('jumlah pengingat dibatasi maxReminders', () {
    final events = [
      for (var i = 0; i < 60; i++)
        event(
          id: '${100 + i}',
          windowOpen: now.add(Duration(hours: 3 + i)),
          windowClose: now.add(Duration(hours: 5 + i)),
        ),
    ];

    final reminders = buildReminders({7: events}, now);

    expect(reminders.length, maxReminders);
    expect(
      reminders.map((reminder) => reminder.id).toSet().length,
      maxReminders,
    );
  });
}
