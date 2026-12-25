import 'package:absen_kuy/core/error/error.dart';
import 'package:absen_kuy/features/notification/domain/notification_gateway.dart';
import 'package:absen_kuy/features/notification/domain/reminder.dart';
import 'package:absen_kuy/features/notification/reminder_sync.dart';
import 'package:absen_kuy/features/recap/domain/recap.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

class FakeGateway implements NotificationGateway {
  final pendingMap = <int, String?>{};
  final scheduled = <int>[];
  final cancelled = <int>[];
  int permissionRequests = 0;

  @override
  Future<Map<int, String?>> pending() async => Map.of(pendingMap);

  @override
  Future<void> schedule(Reminder reminder) async {
    scheduled.add(reminder.id);
    pendingMap[reminder.id] = reminder.payload;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    pendingMap.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelled.addAll(pendingMap.keys);
    pendingMap.clear();
  }

  @override
  Future<void> requestPermission() async {
    permissionRequests++;
  }

  @override
  Future<void> showAttendanceRecorded(String eventId) async {}
}

RecapEvent event({
  String id = '41',
  required DateTime windowOpen,
  required DateTime windowClose,
}) {
  return RecapEvent(
    id: id,
    title: 'Rapat Pleno',
    windowOpen: windowOpen,
    windowClose: windowClose,
  );
}

void main() {
  late DateTime open;

  setUp(() {
    open = DateTime.now().toUtc().add(const Duration(days: 1));
  });

  test('sinkronisasi pertama menjadwalkan dua pengingat per kegiatan', () async {
    final gateway = FakeGateway();
    final sync = ReminderSync(
      gateway: gateway,
      getEvents: (_) async => [
        event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
      ],
    );

    await sync.sync([1]);

    expect(gateway.scheduled, [82, 83]);
    expect(gateway.pendingMap.keys.toSet(), {82, 83});
    expect(gateway.cancelled, isEmpty);
  });

  test('sinkronisasi ulang dengan kegiatan sama tidak menjadwalkan lagi', () async {
    final gateway = FakeGateway();
    final events = [
      event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
    ];
    final sync = ReminderSync(gateway: gateway, getEvents: (_) async => events);

    await sync.sync([1]);
    final afterFirst = List<int>.of(gateway.scheduled);
    await sync.sync([1]);

    expect(afterFirst, [82, 83]);
    expect(gateway.scheduled, afterFirst);
    expect(gateway.pendingMap.keys.toSet(), {82, 83});
  });

  test('jadwal berubah menimpa id pengingat yang sama tanpa duplikat', () async {
    final gateway = FakeGateway();
    var events = [
      event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
    ];
    final sync = ReminderSync(gateway: gateway, getEvents: (_) async => events);

    await sync.sync([1]);
    final openLater = open.add(const Duration(hours: 3));
    events = [
      event(
        windowOpen: openLater,
        windowClose: openLater.add(const Duration(hours: 2)),
      ),
    ];
    await sync.sync([1]);

    expect(gateway.scheduled, [82, 83, 82, 83]);
    expect(gateway.pendingMap.keys.toList().length, 2);
    expect(gateway.pendingMap.keys.toSet(), {82, 83});
    expect(gateway.cancelled, isEmpty);
  });

  test('kegiatan yang hilang dari daftar membatalkan pengingatnya', () async {
    final gateway = FakeGateway();
    var events = [
      event(windowOpen: open, windowClose: open.add(const Duration(hours: 2))),
    ];
    final sync = ReminderSync(gateway: gateway, getEvents: (_) async => events);

    await sync.sync([1]);
    events = [];
    await sync.sync([1]);

    expect(gateway.cancelled.toSet(), {82, 83});
    expect(gateway.pendingMap, isEmpty);
  });

  test('akses terlarang membatalkan pengingat kelompok tersebut', () async {
    final gateway = FakeGateway();
    var allowed = true;
    final sync = ReminderSync(
      gateway: gateway,
      getEvents: (_) async {
        if (!allowed) throw const AppFailure.forbidden();
        return [
          event(
            windowOpen: open,
            windowClose: open.add(const Duration(hours: 2)),
          ),
        ];
      },
    );

    await sync.sync([1]);
    expect(gateway.pendingMap.keys.toSet(), {82, 83});

    allowed = false;
    await sync.sync([1]);

    expect(gateway.cancelled.toSet(), {82, 83});
    expect(gateway.pendingMap, isEmpty);
  });

  test('gangguan jaringan mempertahankan pengingat yang sudah ada', () async {
    final gateway = FakeGateway();
    var offline = false;
    final sync = ReminderSync(
      gateway: gateway,
      getEvents: (_) async {
        if (offline) throw const AppFailure.offline();
        return [
          event(
            windowOpen: open,
            windowClose: open.add(const Duration(hours: 2)),
          ),
        ];
      },
    );

    await sync.sync([1]);
    expect(gateway.pendingMap.keys.toSet(), {82, 83});
    final scheduledBefore = List<int>.of(gateway.scheduled);

    offline = true;
    await sync.sync([1]);

    expect(gateway.cancelled, isEmpty);
    expect(gateway.pendingMap.keys.toSet(), {82, 83});
    expect(gateway.scheduled, scheduledBefore);
  });
}
