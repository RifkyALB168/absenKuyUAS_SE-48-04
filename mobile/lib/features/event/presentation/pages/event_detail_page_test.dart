import 'dart:ui' as ui;

import 'package:absen_kuy/features/event/domain/entities/event.dart';
import 'package:absen_kuy/features/event/domain/repositories/event_repository.dart';
import 'package:absen_kuy/features/event/presentation/pages/event_detail_page.dart';
import 'package:absen_kuy/features/event/presentation/pages/event_form_page.dart';
import 'package:absen_kuy/features/event/presentation/pages/kegiatan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

/// Tile provider tanpa jaringan: setiap tile berupa gambar transparan 1x1.
class _FakeTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _TransparentImage();
}

class _TransparentImage extends ImageProvider<_TransparentImage> {
  @override
  Future<_TransparentImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_TransparentImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _TransparentImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load());

  Future<ImageInfo> _load() async {
    final ui.Codec codec = await ui.instantiateImageCodec(
      TileProvider.transparentImage,
    );
    final ui.FrameInfo frame = await codec.getNextFrame();
    return ImageInfo(image: frame.image);
  }
}

class _FakeEventRepository implements EventRepository {
  final List<Event> updated = <Event>[];
  Event? result;
  Object? error;

  @override
  Future<Event> createEvent(Event event) async => event;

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
      throw UnimplementedError('tidak dipakai detail');
}

Event _event({EventStatus status = EventStatus.published}) {
  return Event(
    id: '41',
    groupId: '7',
    title: 'Rapat Pleno & Evaluasi Mingguan',
    description: 'Evaluasi progkerma.',
    schedule: DateTime(2026, 12, 18, 15, 30),
    windowOpen: DateTime(2026, 12, 18, 15),
    windowClose: DateTime(2026, 12, 18, 17),
    latitude: -6.973210,
    longitude: 107.638400,
    radiusMeters: 50,
    status: status,
    creatorId: '3',
    createdAt: DateTime(2026, 12, 16, 2, 11, 7),
    updatedAt: DateTime(2026, 12, 16, 2, 11, 7),
  );
}

Future<void> _openDetail(
  WidgetTester tester, {
  required Event event,
  EventRepository? repository,
  bool isManaged = true,
}) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final kegiatan = Kegiatan.fromEvent(event, 'UKM CCI');
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open-detail'),
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => EventDetailPage(
                    kegiatan: kegiatan,
                    initialEvent: event,
                    eventRepository: repository,
                    groupName: 'UKM CCI',
                    isManaged: isManaged,
                    mapTileProvider: _FakeTileProvider(),
                  ),
                ),
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-detail')));
  await tester.pumpAndSettle();
}

void main() {
  group('EventDetailPage aksi pengurus', () {
    testWidgets('Pengurus melihat Ubah dan Batalkan untuk kegiatan published',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openDetail(tester, event: _event(), repository: repo);

      expect(find.text('Ubah Kegiatan'), findsOneWidget);
      expect(find.text('Batalkan Kegiatan'), findsOneWidget);
    });

    testWidgets('bukan Pengurus tidak melihat aksi', (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openDetail(
        tester,
        event: _event(),
        repository: repo,
        isManaged: false,
      );

      expect(find.text('Ubah Kegiatan'), findsNothing);
      expect(find.text('Batalkan Kegiatan'), findsNothing);
    });

    testWidgets('kegiatan dibatalkan tidak menampilkan aksi',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openDetail(
        tester,
        event: _event(status: EventStatus.cancelled),
        repository: repo,
      );

      expect(find.text('Ubah Kegiatan'), findsNothing);
      expect(find.text('Batalkan Kegiatan'), findsNothing);
      expect(
        find.text('Kegiatan dibatalkan. Presensi tidak tersedia.'),
        findsOneWidget,
      );
    });

    testWidgets('Batalkan meminta konfirmasi; Tidak tidak memanggil repository',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openDetail(tester, event: _event(), repository: repo);

      await tester.tap(find.text('Batalkan Kegiatan'));
      await tester.pumpAndSettle();

      expect(find.text('Batalkan kegiatan ini?'), findsOneWidget);
      await tester.tap(find.text('Tidak'));
      await tester.pumpAndSettle();

      expect(repo.updated, isEmpty);
      expect(find.text('Batalkan Kegiatan'), findsOneWidget);
    });

    testWidgets('Batalkan mengirim status cancelled setelah dikonfirmasi',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openDetail(tester, event: _event(), repository: repo);

      await tester.tap(find.text('Batalkan Kegiatan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();

      expect(repo.updated, hasLength(1));
      expect(repo.updated.single.status, EventStatus.cancelled);
      expect(repo.updated.single.id, '41');
    });

    testWidgets('Ubah membuka EventFormPage dengan initialEvent',
        (WidgetTester tester) async {
      final repo = _FakeEventRepository();
      await _openDetail(tester, event: _event(), repository: repo);

      await tester.tap(find.text('Ubah Kegiatan'));
      await tester.pumpAndSettle();

      final form = tester.widget<EventFormPage>(find.byType(EventFormPage));
      expect(form.initialEvent?.id, '41');
    });
  });
}
