import 'package:absen_kuy/features/event/presentation/pages/geofence_picker_page.dart';
import 'package:absen_kuy/features/event/presentation/widgets/google_maps_test_platform.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

Future<void> _openPicker(
  WidgetTester tester, {
  required Future<String?> Function(double, double) reverseGeocode,
  Future<({double latitude, double longitude})?> Function()? locate,
  double? initialLatitude,
  double? initialLongitude,
  int? initialRadiusMeters,
  String? initialAddress,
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
                          initialLatitude: initialLatitude,
                          initialLongitude: initialLongitude,
                          initialRadiusMeters: initialRadiusMeters,
                          initialAddress: initialAddress,
                          reverseGeocode: reverseGeocode,
                          locate: locate,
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
  late GoogleMapsFlutterPlatform originalPlatform;

  setUp(() {
    originalPlatform = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = FakeGoogleMapsFlutterPlatform();
  });

  tearDown(() {
    GoogleMapsFlutterPlatform.instance = originalPlatform;
  });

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

      tester
          .widget<GoogleMap>(find.byType(GoogleMap))
          .onTap!(const LatLng(-6.974000, 107.639000));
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
      GeofenceSelection? popped;
      await _openPicker(
        tester,
        reverseGeocode: (double lat, double lng) async =>
            throw Exception('geocoder tidak tersedia'),
        onPopped: (GeofenceSelection? result) => popped = result,
      );

      await tester.tap(find.byKey(const Key('geofence-radius-100')));
      await tester.pumpAndSettle();

      tester
          .widget<GoogleMap>(find.byType(GoogleMap))
          .onTap!(const LatLng(-6.974000, 107.639000));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final Text address = tester.widget<Text>(
        find.byKey(const Key('geofence-address')),
      );
      expect(address.data, matches(RegExp(r'^-?\d+\.\d{6}, -?\d+\.\d{6}$')));

      await tester.tap(find.byKey(const Key('geofence-confirm')));
      await tester.pumpAndSettle();

      expect(popped, isNotNull);
      expect(popped!.latitude, closeTo(-6.974000, 1e-9));
      expect(popped!.longitude, closeTo(107.639000, 1e-9));
      expect(popped!.address, isNull);
    });

    testWidgets('picker tersemai dari nilai awal dan konfirmasi tanpa ubah '
        'mengembalikan nilai yang sama', (WidgetTester tester) async {
      GeofenceSelection? popped;
      await _openPicker(
        tester,
        reverseGeocode: (double lat, double lng) async => 'Alamat Baru',
        initialLatitude: -6.900000,
        initialLongitude: 107.600000,
        initialRadiusMeters: 120,
        initialAddress: 'Alamat Tersimpan',
        onPopped: (GeofenceSelection? result) => popped = result,
      );

      expect(find.text('Alamat Tersimpan'), findsWidgets);
      expect(find.text('-6.900000'), findsWidgets);
      expect(find.text('107.600000'), findsWidgets);
      expect(find.text('120 Meter'), findsOneWidget);

      await tester.tap(find.byKey(const Key('geofence-confirm')));
      await tester.pumpAndSettle();

      expect(popped, isNotNull);
      expect(popped!.latitude, closeTo(-6.900000, 1e-9));
      expect(popped!.longitude, closeTo(107.600000, 1e-9));
      expect(popped!.radiusMeters, 120);
      expect(popped!.address, 'Alamat Tersimpan');
    });

    testWidgets('picker tersemai tanpa alamat awal menampilkan koordinat '
        'dan mengembalikan alamat null', (WidgetTester tester) async {
      GeofenceSelection? popped;
      await _openPicker(
        tester,
        reverseGeocode: (double lat, double lng) async => 'Alamat Baru',
        initialLatitude: -6.910000,
        initialLongitude: 107.610000,
        initialRadiusMeters: 75,
        onPopped: (GeofenceSelection? result) => popped = result,
      );

      final Text address = tester.widget<Text>(
        find.byKey(const Key('geofence-address')),
      );
      expect(address.data, '-6.910000, 107.610000');

      await tester.tap(find.byKey(const Key('geofence-confirm')));
      await tester.pumpAndSettle();

      expect(popped, isNotNull);
      expect(popped!.address, isNull);
      expect(popped!.radiusMeters, 75);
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
