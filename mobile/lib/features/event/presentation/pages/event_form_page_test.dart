import 'package:absen_kuy/features/event/domain/entities/event.dart';
import 'package:absen_kuy/features/event/domain/repositories/event_repository.dart';
import 'package:absen_kuy/features/event/presentation/pages/event_form_page.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

class _RepoError implements Exception {
  const _RepoError(this.message);

  final String message;

  @override
  String toString() => message;
}

class _FakeEventRepository implements EventRepository {
  final List<Event> created = <Event>[];
  final List<Event> updated = <Event>[];
  Event? result;
  Object? error;

  @override
  Future<Event> createEvent(Event event) async {
    final failure = error;
    if (failure != null) throw failure;
    created.add(event);
    return result ?? event.copyWith(id: '99');
  }

  @override
  Future<Event> updateEvent(Event event) async {
    final failure = error;
    if (failure != null) throw failure;
    updated.add(event);
    return result ?? event;
  }

  @override
  Future<List<Event>> getGroupEvents(String groupId) async => <Event>[];

  @override
  Future<Event> getEventById(String id) async =>
      throw UnimplementedError('tidak dipakai form');
}

Event _event({
  int radiusMeters = 50,
  String? address,
  DateTime? windowOpen,
  DateTime? windowClose,
}) {
  final open = windowOpen ?? DateTime(2026, 12, 18, 15);
  return Event(
    id: '41',
    groupId: '7',
    title: 'Rapat Pleno & Evaluasi Mingguan',
    description: 'Evaluasi progkerma.',
    schedule: DateTime(2026, 12, 18, 15, 30),
    windowOpen: open,
    windowClose: windowClose ?? DateTime(2026, 12, 18, 17),
    latitude: -6.973210,
    longitude: 107.638400,
    address: address,
    radiusMeters: radiusMeters,
    status: EventStatus.published,
    creatorId: '3',
    createdAt: DateTime(2026, 12, 16, 2, 11, 7),
    updatedAt: DateTime(2026, 12, 16, 2, 11, 7),
  );
}

Future<void> _openForm(
  WidgetTester tester,
  Widget form, {
  void Function(Event?)? onPopped,
}) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open-form'),
              onPressed: () async {
                final result = await Navigator.of(context).push<Event>(
                  MaterialPageRoute<Event>(builder: (_) => form),
                );
                onPopped?.call(result);
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-form')));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('event-save')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('event-save')));
  await tester.pump();
}

void main() {
  group('EventFormPage validasi', () {
    testWidgets('window_close sebelum window_open ditolak dengan galat inline',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openForm(
        tester,
        EventFormPage(
          repository: repo,
          initialEvent: _event(
            windowOpen: DateTime(2026, 12, 18, 15),
            windowClose: DateTime(2026, 12, 18, 14),
          ),
        ),
      );

      await _save(tester);
      await tester.pump();

      expect(
        find.text('Jendela presensi tutup harus setelah jendela buka.'),
        findsOneWidget,
      );
      expect(repo.created, isEmpty);
      expect(repo.updated, isEmpty);
    });

    testWidgets('window_close sama dengan window_open ditolak',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openForm(
        tester,
        EventFormPage(
          repository: repo,
          initialEvent: _event(
            windowOpen: DateTime(2026, 12, 18, 15),
            windowClose: DateTime(2026, 12, 18, 15),
          ),
        ),
      );

      await _save(tester);
      await tester.pump();

      expect(
        find.text('Jendela presensi tutup harus setelah jendela buka.'),
        findsOneWidget,
      );
      expect(repo.created, isEmpty);
      expect(repo.updated, isEmpty);
    });

    testWidgets('radius kurang dari 30 ditolak dan tidak di-clamp',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openForm(
        tester,
        EventFormPage(
          repository: repo,
          initialEvent: _event(radiusMeters: 29),
        ),
      );

      await _save(tester);
      await tester.pump();

      expect(find.text('Radius minimal 30 meter.'), findsOneWidget);
      expect(find.text('29 m'), findsOneWidget);
      expect(repo.created, isEmpty);
      expect(repo.updated, isEmpty);
    });

    testWidgets('radius tepat 30 diterima', (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      Event? popped;
      await _openForm(
        tester,
        EventFormPage(
          repository: repo,
          initialEvent: _event(radiusMeters: 30),
        ),
        onPopped: (Event? event) => popped = event,
      );

      await _save(tester);
      await tester.pumpAndSettle();

      expect(find.text('Radius minimal 30 meter.'), findsNothing);
      expect(repo.updated, hasLength(1));
      expect(repo.updated.single.radiusMeters, 30);
      expect(popped, isNotNull);
      expect(popped!.radiusMeters, 30);
    });

    testWidgets('alamat kosong pada ringkasan menampilkan koordinat',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openForm(
        tester,
        EventFormPage(
          repository: repo,
          initialEvent: _event(address: '   '),
        ),
      );

      // Garis alamat memakai koordinat, sama seperti garis koordinat di bawahnya.
      expect(find.text('-6.973210, 107.638400'), findsNWidgets(2));
      expect(find.text('   '), findsNothing);
    });

    testWidgets('judul kosong ditolak', (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openForm(tester, EventFormPage(repository: repo));

      await tester.enterText(find.byKey(const Key('event-title')), '   ');
      await _save(tester);
      await tester.pump();

      expect(find.text('Judul kegiatan wajib diisi.'), findsOneWidget);
      expect(repo.created, isEmpty);
      expect(repo.updated, isEmpty);
    });
  });

  group('EventFormPage simpan', () {
    testWidgets('isian valid memanggil createEvent dan pop dengan Event',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      repo.result = _event().copyWith(id: '99', title: 'Weekly Riset');
      Event? popped;
      await _openForm(
        tester,
        EventFormPage(repository: repo, groupId: '7'),
        onPopped: (Event? event) => popped = event,
      );

      await _save(tester);
      await tester.pumpAndSettle();

      expect(repo.created, hasLength(1));
      final sent = repo.created.single;
      expect(sent.title, 'Weekly Riset & Development');
      expect(sent.groupId, '7');
      expect(sent.radiusMeters, 50);
      expect(sent.windowClose.isAfter(sent.windowOpen), isTrue);
      expect(popped?.id, '99');
      expect(find.byType(EventFormPage), findsNothing);
    });

    testWidgets('galat repository menampilkan SnackBar dan mempertahankan isian',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository()
        ..error = const _RepoError('Server sedang bermasalah. Coba lagi nanti.');
      Event? popped;
      await _openForm(
        tester,
        EventFormPage(repository: repo, groupId: '7'),
        onPopped: (Event? event) => popped = event,
      );
      await tester.enterText(
        find.byKey(const Key('event-title')),
        'Rapat Mingguan',
      );

      await _save(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Server sedang bermasalah. Coba lagi nanti.'),
          findsOneWidget);
      expect(find.byType(EventFormPage), findsOneWidget);
      expect(popped, isNull);
      final title = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('event-title')),
          matching: find.byType(TextField),
        ),
      );
      expect(title.controller?.text, 'Rapat Mingguan');
    });
  });
}
