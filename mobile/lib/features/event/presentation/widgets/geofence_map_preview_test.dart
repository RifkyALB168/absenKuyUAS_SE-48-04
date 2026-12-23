import 'package:absen_kuy/features/event/presentation/widgets/geofence_map_preview.dart';
import 'package:absen_kuy/features/event/presentation/widgets/google_maps_test_platform.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

void main() {
  late GoogleMapsFlutterPlatform originalPlatform;

  setUp(() {
    originalPlatform = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = FakeGoogleMapsFlutterPlatform();
  });

  tearDown(() {
    GoogleMapsFlutterPlatform.instance = originalPlatform;
  });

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
          ),
        ),
      ),
    ),
  );

  testWidgets('kamera awal, lingkaran radius, dan jumlah marker sesuai',
      (WidgetTester tester) async {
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

    final GoogleMap map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(
      map.initialCameraPosition.target,
      const LatLng(-6.973210, 107.638400),
    );
    expect(map.initialCameraPosition.zoom, 16);
    expect(map.circles, hasLength(1));
    final Circle circle = map.circles.single;
    expect(circle.center, const LatLng(-6.973210, 107.638400));
    expect(circle.radius, 75);
    expect(map.markers, hasLength(3));
    expect(map.myLocationEnabled, isFalse);
  });

  testWidgets('tap peta diteruskan ke callback', (WidgetTester tester) async {
    final taps = <LatLng>[];
    await pumpPreview(
      tester,
      radiusMeter: 50,
      onTap: taps.add,
    );
    await tester.pump();

    const LatLng point = LatLng(-6.974500, 107.639500);
    tester.widget<GoogleMap>(find.byType(GoogleMap)).onTap!(point);
    await tester.pump();

    expect(taps, <LatLng>[point]);
  });
}
