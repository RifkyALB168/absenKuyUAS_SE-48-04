import 'dart:ui' as ui;

import 'package:absen_kuy/features/event/presentation/pages/geofence_picker_page.dart';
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

Future<void> _openPicker(
  WidgetTester tester, {
  required Future<String?> Function(double, double) reverseGeocode,
  Future<({double latitude, double longitude})?> Function()? locate,
  void Function(GeofenceSelection?)? onPopped,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open-picker'),
              onPressed: () async {
                final GeofenceSelection? result = await Navigator.of(context)
                    .push<GeofenceSelection>(
                      MaterialPageRoute<GeofenceSelection>(
                        builder: (_) => GeofencePickerPage(
                          reverseGeocode: reverseGeocode,
                          locate: locate,
                          tileProvider: _FakeTileProvider(),
                        ),
                      ),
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
  await tester.tap(find.byKey(const Key('open-picker')));
  await tester.pumpAndSettle();
}

void main() {
  group('GeofencePickerPage', () {
    testWidgets('tap peta dan chip radius memperbarui GeofenceSelection',
        (WidgetTester tester) async {
      GeofenceSelection? popped;
      final calls = <(double, double)>[];
      await _openPicker(
        tester,
        reverseGeocode: (double lat, double lng) async {
          calls.add((lat, lng));
          return 'Lokasi Pilihan';
        },
        onPopped: (GeofenceSelection? result) => popped = result,
      );

      expect(find.text('Lokasi Pilihan'), findsNothing);

      await tester.tap(find.byType(FlutterMap));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(calls, hasLength(1));
      expect(find.text('Lokasi Pilihan'), findsWidgets);

      await tester.tap(find.byKey(const Key('geofence-radius-100')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('geofence-confirm')));
      await tester.pumpAndSettle();

      expect(popped, isNotNull);
      expect(popped!.radiusMeters, 100);
      expect(popped!.address, 'Lokasi Pilihan');
      expect(popped!.latitude, closeTo(calls.single.$1, 1e-9));
      expect(popped!.longitude, closeTo(calls.single.$2, 1e-9));
    });

    testWidgets('geocoding gagal menampilkan koordinat sebagai fallback',
        (WidgetTester tester) async {
      await _openPicker(
        tester,
        reverseGeocode: (double lat, double lng) async =>
            throw Exception('geocoder tidak tersedia'),
      );

      await tester.tap(find.byKey(const Key('geofence-radius-100')));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FlutterMap));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final Text address = tester.widget<Text>(
        find.byKey(const Key('geofence-address')),
      );
      expect(address.data, matches(RegExp(r'^-?\d+\.\d{6}, -?\d+\.\d{6}$')));
    });

    testWidgets('tombol lokasi memindahkan titik ke posisi saat ini',
        (WidgetTester tester) async {
      GeofenceSelection? popped;
      await _openPicker(
        tester,
        reverseGeocode: (double lat, double lng) async => 'Lokasi Baru',
        locate: () async => (latitude: -6.975000, longitude: 107.630000),
        onPopped: (GeofenceSelection? result) => popped = result,
      );

      await tester.tap(find.byKey(const Key('geofence-locate')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('geofence-confirm')));
      await tester.pumpAndSettle();

      expect(popped, isNotNull);
      expect(popped!.latitude, -6.975000);
      expect(popped!.longitude, 107.630000);
      expect(popped!.address, 'Lokasi Baru');
    });
  });
}
