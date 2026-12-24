import 'dart:async';

import 'package:flutter/services.dart' show PlatformViewCreatedCallback;
import 'package:flutter/widgets.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

/// Platform Google Maps palsu untuk widget test tanpa platform view asli.
///
/// Mencatat konfigurasi awal dan pembaruan peta, serta menyediakan stream event
/// broadcast yang bisa diisi (mis. [emitTap]).
class FakeGoogleMapsFlutterPlatform extends GoogleMapsFlutterPlatform {
  final List<int> createdIds = <int>[];
  final Map<int, FakeMapState> maps = <int, FakeMapState>{};

  /// Stream event mentah; dipakai [emitTap] dan event lain.
  final StreamController<MapEvent<dynamic>> _events =
      StreamController<MapEvent<dynamic>>.broadcast();

  FakeMapState get lastMap => maps[createdIds.last]!;

  @override
  Future<void> init(int mapId) async {}

  @override
  Future<void> updateMapConfiguration(
    MapConfiguration configuration, {
    required int mapId,
  }) async {
    maps[mapId]?.mapConfigurations.add(configuration);
  }

  @override
  Future<void> updateMarkers(
    MarkerUpdates markerUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.markerUpdates.add(markerUpdates);
  }

  @override
  Future<void> updatePolygons(
    PolygonUpdates polygonUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.polygonUpdates.add(polygonUpdates);
  }

  @override
  Future<void> updatePolylines(
    PolylineUpdates polylineUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.polylineUpdates.add(polylineUpdates);
  }

  @override
  Future<void> updateCircles(
    CircleUpdates circleUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.circleUpdates.add(circleUpdates);
  }

  @override
  Future<void> updateHeatmaps(
    HeatmapUpdates heatmapUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.heatmapUpdates.add(heatmapUpdates);
  }

  @override
  Future<void> updateTileOverlays({
    required Set<TileOverlay> newTileOverlays,
    required int mapId,
  }) async {
    maps[mapId]?.tileOverlays.add(newTileOverlays);
  }

  @override
  Future<void> updateClusterManagers(
    ClusterManagerUpdates clusterManagerUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.clusterManagerUpdates.add(clusterManagerUpdates);
  }

  @override
  Future<void> updateGroundOverlays(
    GroundOverlayUpdates groundOverlayUpdates, {
    required int mapId,
  }) async {
    maps[mapId]?.groundOverlayUpdates.add(groundOverlayUpdates);
  }

  @override
  Future<void> clearTileCache(TileOverlayId tileOverlayId, {required int mapId}) async {}

  @override
  Future<void> animateCamera(CameraUpdate cameraUpdate, {required int mapId}) async {
    maps[mapId]?.cameraUpdates.add(cameraUpdate);
  }

  @override
  Future<void> animateCameraWithConfiguration(
    CameraUpdate cameraUpdate,
    CameraUpdateAnimationConfiguration configuration, {
    required int mapId,
  }) async {
    maps[mapId]?.cameraUpdates.add(cameraUpdate);
  }

  @override
  Future<void> moveCamera(CameraUpdate cameraUpdate, {required int mapId}) async {
    maps[mapId]?.cameraUpdates.add(cameraUpdate);
  }

  @override
  Future<void> setMapStyle(String? mapStyle, {required int mapId}) async {}

  @override
  void dispose({required int mapId}) {
    maps[mapId]?.disposed = true;
  }

  @override
  Stream<CameraMoveStartedEvent> onCameraMoveStarted({required int mapId}) =>
      _events.stream.where((e) => e is CameraMoveStartedEvent).cast();

  @override
  Stream<CameraMoveEvent> onCameraMove({required int mapId}) =>
      _events.stream.where((e) => e is CameraMoveEvent).cast();

  @override
  Stream<CameraIdleEvent> onCameraIdle({required int mapId}) =>
      _events.stream.where((e) => e is CameraIdleEvent).cast();

  @override
  Stream<MarkerTapEvent> onMarkerTap({required int mapId}) =>
      _events.stream.where((e) => e is MarkerTapEvent).cast();

  @override
  Stream<InfoWindowTapEvent> onInfoWindowTap({required int mapId}) =>
      _events.stream.where((e) => e is InfoWindowTapEvent).cast();

  @override
  Stream<MarkerDragStartEvent> onMarkerDragStart({required int mapId}) =>
      _events.stream.where((e) => e is MarkerDragStartEvent).cast();

  @override
  Stream<MarkerDragEvent> onMarkerDrag({required int mapId}) =>
      _events.stream.where((e) => e is MarkerDragEvent).cast();

  @override
  Stream<MarkerDragEndEvent> onMarkerDragEnd({required int mapId}) =>
      _events.stream.where((e) => e is MarkerDragEndEvent).cast();

  @override
  Stream<PolylineTapEvent> onPolylineTap({required int mapId}) =>
      _events.stream.where((e) => e is PolylineTapEvent).cast();

  @override
  Stream<PolygonTapEvent> onPolygonTap({required int mapId}) =>
      _events.stream.where((e) => e is PolygonTapEvent).cast();

  @override
  Stream<CircleTapEvent> onCircleTap({required int mapId}) =>
      _events.stream.where((e) => e is CircleTapEvent).cast();

  @override
  Stream<PointOfInterestTapEvent> onPointOfInterestTap({required int mapId}) =>
      _events.stream.where((e) => e is PointOfInterestTapEvent).cast();

  @override
  Stream<MapTapEvent> onTap({required int mapId}) =>
      _events.stream.where((e) => e is MapTapEvent).cast();

  @override
  Stream<MapLongPressEvent> onLongPress({required int mapId}) =>
      _events.stream.where((e) => e is MapLongPressEvent).cast();

  @override
  Stream<ClusterTapEvent> onClusterTap({required int mapId}) =>
      _events.stream.where((e) => e is ClusterTapEvent).cast();

  @override
  Stream<GroundOverlayTapEvent> onGroundOverlayTap({required int mapId}) =>
      _events.stream.where((e) => e is GroundOverlayTapEvent).cast();

  /// Kirim event tap peta ke map terakhir yang dibuat.
  void emitTap(LatLng position) {
    _events.add(MapTapEvent(createdIds.last, position));
  }

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapObjects mapObjects = const MapObjects(),
    MapConfiguration mapConfiguration = const MapConfiguration(),
  }) {
    if (!maps.containsKey(creationId)) {
      createdIds.add(creationId);
      maps[creationId] = FakeMapState(
        widgetConfiguration: widgetConfiguration,
        mapObjects: mapObjects,
        mapConfiguration: mapConfiguration,
      );
      onPlatformViewCreated(creationId);
    }
    return const SizedBox.expand();
  }
}

/// Keadaan peta palsu: konfigurasi awal dan daftar pembaruan yang diterima.
class FakeMapState {
  FakeMapState({
    required this.widgetConfiguration,
    required this.mapObjects,
    required this.mapConfiguration,
  });

  final MapWidgetConfiguration widgetConfiguration;
  final MapObjects mapObjects;
  final MapConfiguration mapConfiguration;

  final List<MapConfiguration> mapConfigurations = <MapConfiguration>[];
  final List<MarkerUpdates> markerUpdates = <MarkerUpdates>[];
  final List<CircleUpdates> circleUpdates = <CircleUpdates>[];
  final List<PolygonUpdates> polygonUpdates = <PolygonUpdates>[];
  final List<PolylineUpdates> polylineUpdates = <PolylineUpdates>[];
  final List<HeatmapUpdates> heatmapUpdates = <HeatmapUpdates>[];
  final List<Set<TileOverlay>> tileOverlays = <Set<TileOverlay>>[];
  final List<ClusterManagerUpdates> clusterManagerUpdates = <ClusterManagerUpdates>[];
  final List<GroundOverlayUpdates> groundOverlayUpdates = <GroundOverlayUpdates>[];
  final List<CameraUpdate> cameraUpdates = <CameraUpdate>[];
  bool disposed = false;
}
