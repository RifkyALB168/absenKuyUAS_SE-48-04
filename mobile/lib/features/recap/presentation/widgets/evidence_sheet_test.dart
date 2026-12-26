import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:absen_kuy/features/event/presentation/widgets/geofence_map_preview.dart';
import 'package:absen_kuy/features/recap/domain/recap.dart';
import 'package:absen_kuy/features/recap/domain/recap_repository.dart';
import 'package:absen_kuy/features/recap/presentation/widgets/evidence_sheet.dart';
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

class _FakeRecapRepository implements RecapRepository {
  @override
  Future<List<RecapEvent>> getEvents(int groupId) async => const [];

  @override
  Future<Recap> getRecap(String eventId) async => throw UnimplementedError();

  @override
  Future<({String name, Uint8List bytes})> getCsv(String eventId) async =>
      throw UnimplementedError();

  @override
  Future<Uint8List> getPhoto(String eventId, int attendanceId) async =>
      Uint8List(0);
}

final _event = RecapEvent(
  id: '1',
  title: 'Kegiatan 1',
  windowOpen: DateTime.utc(2026, 12, 1, 1),
  windowClose: DateTime.utc(2026, 12, 1, 2),
  latitude: -6.97,
  longitude: 107.63,
  radiusMeters: 50,
  address: 'Student Center',
);

void main() {

  testWidgets('peserta dengan titik dan koordinat kegiatan menampilkan peta',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final participant = RecapParticipant(
      userId: 2,
      name: 'Budi',
      username: 'budi',
      nim: 'N1',
      status: RecapStatus.hadir,
      location: const RecapLocation(
        latitude: -6.9701,
        longitude: 107.6301,
        distanceMeters: 12.34,
        accuracyMeters: 5,
        isMocked: false,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const Key('open-sheet'),
                onPressed: () => showEvidenceSheet(
                  context,
                  eventId: '1',
                  participant: participant,
                  repository: _FakeRecapRepository(),
                  event: _event,
                  mapTileProvider: _FakeTileProvider(),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-sheet')));
    await tester.pumpAndSettle();

    final preview = tester.widget<GeofenceMapPreview>(
      find.byType(GeofenceMapPreview),
    );
    expect(preview.markers, hasLength(2));
    expect(preview.latitude, -6.97);
    expect(preview.longitude, 107.63);
    expect(find.text('Lokasi palsu terdeteksi'), findsNothing);
  });

  testWidgets('peserta tanpa titik lokasi tidak menampilkan peta',
      (WidgetTester tester) async {
    final participant = RecapParticipant(
      userId: 3,
      name: 'Citra',
      username: 'citra',
      nim: 'N1',
      status: RecapStatus.izinDisetujui,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const Key('open-sheet'),
                onPressed: () => showEvidenceSheet(
                  context,
                  eventId: '1',
                  participant: participant,
                  repository: _FakeRecapRepository(),
                  event: _event,
                  mapTileProvider: _FakeTileProvider(),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-sheet')));
    await tester.pumpAndSettle();

    expect(find.byType(GeofenceMapPreview), findsNothing);
  });

  testWidgets('lokasi palsu menampilkan baris peringatan',
      (WidgetTester tester) async {
    final participant = RecapParticipant(
      userId: 2,
      name: 'Budi',
      username: 'budi',
      nim: 'N1',
      status: RecapStatus.hadir,
      location: const RecapLocation(
        latitude: -6.9701,
        longitude: 107.6301,
        distanceMeters: 12.34,
        accuracyMeters: 5,
        isMocked: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const Key('open-sheet'),
                onPressed: () => showEvidenceSheet(
                  context,
                  eventId: '1',
                  participant: participant,
                  repository: _FakeRecapRepository(),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-sheet')));
    await tester.pumpAndSettle();

    expect(find.text('Lokasi palsu terdeteksi'), findsOneWidget);
  });
}
