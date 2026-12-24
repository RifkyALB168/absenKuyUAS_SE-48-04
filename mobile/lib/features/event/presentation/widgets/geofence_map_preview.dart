import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/theme/app_colors.dart';

/// Titik tambahan di atas peta, mis. posisi presensi peserta.
class GeofenceMarker {
  const GeofenceMarker({
    required this.latitude,
    required this.longitude,
    this.color = AppColors.success,
    this.icon = Icons.person_pin_circle_outlined,
  });

  final double latitude;
  final double longitude;
  final Color color;
  final IconData icon;
}

/// Peta titik & radius geofence memakai [GoogleMap]. Kunci API Google Maps
/// dibaca dari `MAPS_API_KEY` pada `android/local.properties` atau environment.
class GeofenceMapPreview extends StatefulWidget {
  const GeofenceMapPreview({
    super.key,
    required this.radiusMeter,
    this.centerLabel = 'Student Center',
    this.showTooltip = true,
    this.showRadiusLabel = true,
    this.latitude = -6.973210,
    this.longitude = 107.638400,
    this.onTap,
    this.markers = const <GeofenceMarker>[],
  });

  /// Radius lingkaran geofence dalam meter.
  final int radiusMeter;

  /// Nama titik tengah yang tampil di bawah pin.
  final String centerLabel;

  /// Kartu petunjuk "Geser peta untuk tentukan titik tengah".
  final bool showTooltip;

  /// Label "R ≈ 50 Meter" di atas lingkaran.
  final bool showRadiusLabel;

  /// Koordinat titik tengah geofence. Bila null, pakai titik bawaan.
  final double? latitude;
  final double? longitude;

  /// Dipanggil saat peta disentuh; menerima koordinat titik yang disentuh.
  final void Function(LatLng point)? onTap;

  /// Titik tambahan selain pin tengah.
  final List<GeofenceMarker> markers;

  @override
  State<GeofenceMapPreview> createState() => _GeofenceMapPreviewState();
}

class _GeofenceMapPreviewState extends State<GeofenceMapPreview> {
  static const double _initialZoom = 16;
  static const double _defaultLatitude = -6.973210;
  static const double _defaultLongitude = 107.638400;

  double get _latitude => widget.latitude ?? _defaultLatitude;
  double get _longitude => widget.longitude ?? _defaultLongitude;

  GoogleMapController? _controller;

  @override
  void didUpdateWidget(GeofenceMapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      final LatLng target = LatLng(_latitude, _longitude);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final GoogleMapController? controller = _controller;
        if (controller == null) return;
        controller.moveCamera(CameraUpdate.newLatLng(target));
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }

  /// Warna pin bawaan Google Maps dari warna [GeofenceMarker].
  static double _markerHue(Color color) {
    if (color == AppColors.success) return BitmapDescriptor.hueGreen;
    if (color == AppColors.primary) return BitmapDescriptor.hueAzure;
    return BitmapDescriptor.hueRed;
  }

  @override
  Widget build(BuildContext context) {
    final LatLng center = LatLng(_latitude, _longitude);
    final Set<Marker> markers = <Marker>{
      Marker(
        markerId: const MarkerId('geofence-center'),
        position: center,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: InfoWindow(title: widget.centerLabel),
      ),
      for (int i = 0; i < widget.markers.length; i++)
        Marker(
          markerId: MarkerId('geofence-marker-$i'),
          position: LatLng(
            widget.markers[i].latitude,
            widget.markers[i].longitude,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            _markerHue(widget.markers[i].color),
          ),
        ),
    };
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: <Widget>[
        Positioned.fill(
          child: GoogleMap(
            initialCameraPosition: CameraPosition(
              target: center,
              zoom: _initialZoom,
            ),
            onMapCreated: (GoogleMapController controller) =>
                _controller = controller,
            onTap: widget.onTap,
            circles: <Circle>{
              Circle(
                circleId: const CircleId('geofence-radius'),
                center: center,
                radius: widget.radiusMeter.toDouble(),
                fillColor: AppColors.primary.withValues(alpha: 0.07),
                strokeColor: AppColors.primary,
                strokeWidth: 2,
              ),
            },
            markers: markers,
            myLocationEnabled: false,
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.center,
              child: FractionalTranslation(
                translation: const Offset(0, -1),
                child: _CenterPin(label: widget.centerLabel),
              ),
            ),
          ),
        ),
        if (widget.showTooltip || widget.showRadiusLabel)
          Positioned(
            left: 12,
            top: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (widget.showTooltip) const _Tooltip(),
                if (widget.showTooltip && widget.showRadiusLabel)
                  const SizedBox(height: 8),
                if (widget.showRadiusLabel)
                  _RadiusLabel(radiusMeter: widget.radiusMeter),
              ],
            ),
          ),
      ],
    );
  }
}

/// Pin tengah dengan pil nama titik di atasnya.
class _CenterPin extends StatelessWidget {
  const _CenterPin({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.end,
    children: <Widget>[
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(6),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x1A0F172A),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      const Icon(Icons.location_on, size: 32, color: AppColors.primary),
    ],
  );
}

/// Label "R ≈ 50 Meter" berbentuk pil putih.
class _RadiusLabel extends StatelessWidget {
  const _RadiusLabel({required this.radiusMeter});

  final int radiusMeter;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(100),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x1A0F172A),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.adjust, size: 13, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            'R ≈ $radiusMeter Meter',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Kartu petunjuk gelap di atas peta.
class _Tooltip extends StatelessWidget {
  const _Tooltip();

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 210),
    decoration: BoxDecoration(
      color: const Color(0xFF1F2937),
      borderRadius: BorderRadius.circular(10),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.touch_app_outlined, size: 15, color: Colors.white),
        SizedBox(width: 7),
        Flexible(
          child: Text(
            'Geser peta untuk tentukan titik tengah',
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );
}
