import 'dart:ui' as ui;

import 'package:absen_kuy/features/event/presentation/widgets/geofence_map_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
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

void main() {
  Future<void> pumpPreview(
    WidgetTester tester, {
    required int radiusMeter,
    double latitude = -6.973210,
    double longitude = 107.638400,
    List<GeofenceMarker> markers = const <GeofenceMarker>[],
    ValueChanged<LatLng>? onTap,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 240,
          child: GeofenceMapPreview(
            latitude: latitude,
            longitude: longitude,
            radiusMeter: radiusMeter,
            markers: markers,
            centerLabel: 'Student Center',
            onTap: onTap,
            tileProvider: _FakeTileProvider(),
          ),
        ),
      ),
    ),
  );

  testWidgets('pusat awal, lingkaran radius, marker, dan layer sesuai', (
    WidgetTester tester,
  ) async {
    await pumpPreview(
      tester,
      radiusMeter: 75,
      markers: const <GeofenceMarker>[
        GeofenceMarker(latitude: -6.973000, longitude: 107.638000),
        GeofenceMarker(
          latitude: -6.974000,
          longitude: 107.639000,
          color: Color(0xFF2563EB),
        ),
      ],
    );
    await tester.pump();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(TileLayer), findsOneWidget);
    expect(find.byType(CircleLayer), findsOneWidget);
    expect(find.byType(MarkerLayer), findsOneWidget);

    final FlutterMap map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(map.options.initialCenter, const LatLng(-6.973210, 107.638400));
    expect(map.options.initialZoom, 16);

    final CircleMarker circle = tester
        .widget<CircleLayer>(find.byType(CircleLayer))
        .circles
        .single;
    expect(circle.point, const LatLng(-6.973210, 107.638400));
    expect(circle.radius, 75);
    expect(circle.useRadiusInMeter, isTrue);

    final MarkerLayer markerLayer = tester.widget<MarkerLayer>(
      find.byType(MarkerLayer),
    );
    expect(markerLayer.markers, hasLength(3));
    expect(markerLayer.markers.first.point, const LatLng(-6.973210, 107.638400));
  });

  testWidgets('tap peta diteruskan ke callback', (WidgetTester tester) async {
    final taps = <LatLng>[];
    await pumpPreview(tester, radiusMeter: 50, onTap: taps.add);
    await tester.pump();

    const LatLng point = LatLng(-6.974500, 107.639500);
    final FlutterMap map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    map.options.onTap!(const TapPosition(Offset.zero, Offset.zero), point);
    await tester.pump();

    expect(taps, <LatLng>[point]);
  });
}
