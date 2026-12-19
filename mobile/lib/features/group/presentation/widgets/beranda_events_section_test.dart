import 'package:absen_kuy/features/event/domain/entities/event.dart';
import 'package:absen_kuy/features/event/domain/repositories/event_repository.dart';
import 'package:absen_kuy/features/event/data/datasources/event_remote_data_source.dart';
import 'package:absen_kuy/features/event/presentation/pages/event_detail_page.dart';
import 'package:absen_kuy/features/group/domain/entities/ukm.dart';
import 'package:absen_kuy/features/group/presentation/widgets/beranda_events_section.dart';
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

class _FakeEventRepository implements EventRepository {
  _FakeEventRepository(this.events);

  List<Event> events;
  Object? error;
  int groupEventCalls = 0;
  final List<String> requestedGroupIds = <String>[];

  @override
  Future<List<Event>> getGroupEvents(String groupId) async {
    groupEventCalls++;
    requestedGroupIds.add(groupId);
    final failure = error;
    if (failure != null) throw failure;
    return events;
  }

  @override
  Future<Event> getEventById(String id) async {
    throw const EventRemoteFailure(message: 'Detail tidak tersedia');
  }

  @override
  Future<Event> createEvent(Event event) async =>
      throw UnimplementedError('tidak dipakai Beranda');

  @override
  Future<Event> updateEvent(Event event) async =>
      throw UnimplementedError('tidak dipakai Beranda');
}

const Ukm _ukm = Ukm(
  id: 7,
  name: 'UKM CCI',
  role: UkmRole.pengurus,
  memberCount: 32,
);

Event _event({
  required String id,
  required String title,
  required DateTime schedule,
  required DateTime windowOpen,
  required DateTime windowClose,
}) {
  return Event(
    id: id,
    groupId: '7',
    title: title,
    description: 'Deskripsi $title',
    schedule: schedule,
    windowOpen: windowOpen,
    windowClose: windowClose,
    latitude: -6.973210,
    longitude: 107.638400,
    address: 'Gedung Student Center',
    radiusMeters: 50,
    status: EventStatus.published,
    creatorId: '3',
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 1),
  );
}

Future<void> _pumpSection(
  WidgetTester tester,
  _FakeEventRepository repository,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: BerandaEventsSection(
            group: _ukm,
            eventRepository: repository,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final now = DateTime.now();

  group('BerandaEventsSection', () {
    testWidgets('memisahkan kegiatan aktif hari ini dari kegiatan mendatang',
        (WidgetTester tester) async {
      final active = _event(
        id: 'aktif',
        title: 'Rapat Pleno Hari Ini',
        schedule: now.subtract(const Duration(minutes: 10)),
        windowOpen: now.subtract(const Duration(minutes: 30)),
        windowClose: now.add(const Duration(minutes: 30)),
      );
      final upcoming = _event(
        id: 'besok',
        title: 'Latihan Rutin Besok',
        schedule: now.add(const Duration(days: 1)),
        windowOpen: now.add(const Duration(days: 1)),
        windowClose: now.add(const Duration(days: 1, hours: 2)),
      );
      final past = _event(
        id: 'lewat',
        title: 'Kegiatan Sudah Lewat',
        schedule: now.subtract(const Duration(days: 2)),
        windowOpen: now.subtract(const Duration(days: 2)),
        windowClose: now.subtract(const Duration(days: 2)),
      );
      final repository = _FakeEventRepository(<Event>[past, upcoming, active]);

      await _pumpSection(tester, repository);

      expect(repository.requestedGroupIds, <String>['7']);
      expect(find.text('Kegiatan Hari Ini'), findsOneWidget);
      expect(find.text('1 Kegiatan Aktif'), findsOneWidget);
      expect(find.text('Rapat Pleno Hari Ini'), findsOneWidget);
      expect(find.text('Buka & Presensi Sekarang'), findsOneWidget);
      expect(find.textContaining('Tersisa'), findsOneWidget);
      expect(find.textContaining('Radius Presensi: 50 Meter'), findsOneWidget);
      expect(find.text('Kegiatan Mendatang'), findsOneWidget);
      expect(find.text('Latihan Rutin Besok'), findsOneWidget);
      expect(find.text('Belum Mulai'), findsOneWidget);
      expect(find.text('Kegiatan Sudah Lewat'), findsNothing);
      expect(find.text('Buat Kegiatan'), findsNothing);
    });

    testWidgets('mengurutkan kegiatan mendatang dan membatasi 5 kartu',
        (WidgetTester tester) async {
      final unordered = <Event>[
        _event(
          id: 'u3',
          title: 'Mendatang 3',
          schedule: now.add(const Duration(days: 3)),
          windowOpen: now.add(const Duration(days: 3)),
          windowClose: now.add(const Duration(days: 3, hours: 1)),
        ),
        _event(
          id: 'u1',
          title: 'Mendatang 1',
          schedule: now.add(const Duration(days: 1)),
          windowOpen: now.add(const Duration(days: 1)),
          windowClose: now.add(const Duration(days: 1, hours: 1)),
        ),
        _event(
          id: 'u6',
          title: 'Mendatang 6',
          schedule: now.add(const Duration(days: 6)),
          windowOpen: now.add(const Duration(days: 6)),
          windowClose: now.add(const Duration(days: 6, hours: 1)),
        ),
        _event(
          id: 'u2',
          title: 'Mendatang 2',
          schedule: now.add(const Duration(days: 2)),
          windowOpen: now.add(const Duration(days: 2)),
          windowClose: now.add(const Duration(days: 2, hours: 1)),
        ),
        _event(
          id: 'u5',
          title: 'Mendatang 5',
          schedule: now.add(const Duration(days: 5)),
          windowOpen: now.add(const Duration(days: 5)),
          windowClose: now.add(const Duration(days: 5, hours: 1)),
        ),
        _event(
          id: 'u4',
          title: 'Mendatang 4',
          schedule: now.add(const Duration(days: 4)),
          windowOpen: now.add(const Duration(days: 4)),
          windowClose: now.add(const Duration(days: 4, hours: 1)),
        ),
      ];
      final repository = _FakeEventRepository(unordered);

      await _pumpSection(tester, repository);

      expect(find.text('Kegiatan Hari Ini'), findsNothing);
      final titles = <String>[
        'Mendatang 1',
        'Mendatang 2',
        'Mendatang 3',
        'Mendatang 4',
        'Mendatang 5',
      ];
      final positions = <double>[
        for (final title in titles) tester.getTopLeft(find.text(title)).dy,
      ];
      expect(positions, orderedEquals(List<double>.of(positions)..sort()));
      expect(find.text('Mendatang 6'), findsNothing);
    });

    testWidgets('menampilkan teks kosong saat UKM belum punya kegiatan',
        (WidgetTester tester) async {
      final repository = _FakeEventRepository(<Event>[]);

      await _pumpSection(tester, repository);

      expect(find.text('Belum ada kegiatan di UKM ini.'), findsOneWidget);
      expect(find.text('Kegiatan Hari Ini'), findsNothing);
      expect(find.text('Kegiatan Mendatang'), findsNothing);
    });

    testWidgets('error menampilkan pesan dan Coba lagi memuat ulang',
        (WidgetTester tester) async {
      final event = _event(
        id: 'u1',
        title: 'Mendatang Setelah Retry',
        schedule: now.add(const Duration(days: 1)),
        windowOpen: now.add(const Duration(days: 1)),
        windowClose: now.add(const Duration(days: 1, hours: 1)),
      );
      final repository = _FakeEventRepository(<Event>[event])
        ..error = const EventRemoteFailure(message: 'Gagal memuat');

      await _pumpSection(tester, repository);

      expect(repository.groupEventCalls, 1);
      expect(find.text('Terjadi Kesalahan'), findsOneWidget);
      expect(find.text('Mendatang Setelah Retry'), findsNothing);

      repository.error = null;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(repository.groupEventCalls, 2);
      expect(find.text('Mendatang Setelah Retry'), findsOneWidget);
    });

    testWidgets('ketuk kartu mendatang membuka EventDetailPage',
        (WidgetTester tester) async {
      final event = _event(
        id: 'u1',
        title: 'Latihan Rutin',
        schedule: now.add(const Duration(days: 1)),
        windowOpen: now.add(const Duration(days: 1)),
        windowClose: now.add(const Duration(days: 1, hours: 2)),
      );
      final repository = _FakeEventRepository(<Event>[event]);

      await _pumpSection(tester, repository);
      await tester.tap(find.text('Latihan Rutin'));
      await tester.pumpAndSettle();

      final detail = tester.widget<EventDetailPage>(
        find.byType(EventDetailPage),
      );
      expect(detail.initialEvent?.id, 'u1');
      expect(detail.groupName, 'UKM CCI');
      expect(detail.isManaged, isTrue);
    });

    testWidgets('tombol Buka & Presensi Sekarang membuka EventDetailPage',
        (WidgetTester tester) async {
      final active = _event(
        id: 'aktif',
        title: 'Rapat Pleno Hari Ini',
        schedule: now.subtract(const Duration(minutes: 10)),
        windowOpen: now.subtract(const Duration(minutes: 30)),
        windowClose: now.add(const Duration(minutes: 30)),
      );
      final repository = _FakeEventRepository(<Event>[active]);

      await _pumpSection(tester, repository);
      await tester.tap(find.text('Buka & Presensi Sekarang'));
      await tester.pumpAndSettle();

      final detail = tester.widget<EventDetailPage>(
        find.byType(EventDetailPage),
      );
      expect(detail.initialEvent?.id, 'aktif');
      expect(detail.kegiatan.judul, 'Rapat Pleno Hari Ini');
      expect(detail.loadEvent, isNotNull);
    });
  });
}
