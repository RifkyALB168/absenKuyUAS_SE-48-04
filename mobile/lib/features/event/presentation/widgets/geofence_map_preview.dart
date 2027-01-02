import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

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

/// Peta titik & radius geofence memakai [FlutterMap] dengan tile
/// OpenStreetMap. Tidak butuh API key.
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
    this.tileProvider,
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

  /// Penyedia tile; bawaan [NetworkTileProvider]. Test memakai provider tanpa
  /// jaringan.
  final TileProvider? tileProvider;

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

  final MapController _controller = MapController();
  TileProvider? _ownProvider;

  TileProvider get _tileProvider =>
      widget.tileProvider ?? (_ownProvider ??= NetworkTileProvider());

  @override
  void didUpdateWidget(GeofenceMapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      final LatLng target = LatLng(_latitude, _longitude);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.move(target, _controller.camera.zoom);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LatLng center = LatLng(_latitude, _longitude);
    final markerHeight =
        MediaQuery.textScalerOf(context).scale(AppTypography.captionSize) *
            1.5 +
        AppSpacing.sm +
        32;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: <Widget>[
        Positioned.fill(
          child: FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: center,
              initialZoom: _initialZoom,
              onTap: widget.onTap == null
                  ? null
                  : (TapPosition _, LatLng point) => widget.onTap!(point),
            ),
            children: <Widget>[
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.presensiorganisasi.absenkuy',
                maxNativeZoom: 19,
                tileProvider: _tileProvider,
              ),
              CircleLayer(
                circles: <CircleMarker>[
                  CircleMarker(
                    point: center,
                    radius: widget.radiusMeter.toDouble(),
                    useRadiusInMeter: true,
                    color: AppColors.primary.withValues(alpha: 0.07),
                    borderColor: AppColors.primary,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
              MarkerLayer(
                markers: <Marker>[
                  Marker(
                    point: center,
                    width: 150,
                    height: markerHeight,
                    alignment: Alignment.bottomCenter,
                    child: IgnorePointer(
                      child: _CenterPin(label: widget.centerLabel),
                    ),
                  ),
                  for (final GeofenceMarker marker in widget.markers)
                    Marker(
                      point: LatLng(marker.latitude, marker.longitude),
                      width: 30,
                      height: 30,
                      child: IgnorePointer(child: _PointMarker(marker: marker)),
                    ),
                ],
              ),
              SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap contributors',
                alignment: Alignment.bottomRight,
                backgroundColor: AppColors.surface.withValues(alpha: 0.85),
                foregroundColor: AppColors.textPrimary,
              ),
            ],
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
                  const SizedBox(height: AppSpacing.sm),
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
        padding: const EdgeInsets.symmetric(
          horizontal: 7,
          vertical: AppSpacing.xs,
        ),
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
            fontSize: AppTypography.captionSize,
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      const Icon(Icons.location_on, size: 32, color: AppColors.primary),
    ],
  );
}

/// Penanda titik tambahan (mis. posisi presensi peserta).
class _PointMarker extends StatelessWidget {
  const _PointMarker({required this.marker});

  final GeofenceMarker marker;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface,
      shape: BoxShape.circle,
      border: Border.all(color: marker.color, width: 2),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x1A0F172A),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Icon(marker.icon, size: 18, color: marker.color),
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.adjust, size: 13, color: AppColors.primary),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'R ≈ $radiusMeter Meter',
            style: const TextStyle(
              fontSize: AppTypography.captionSize,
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
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 9),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.touch_app_outlined, size: 15, color: Colors.white),
        SizedBox(width: 7),
        Flexible(
          child: Text(
            'Geser peta untuk tentukan titik tengah',
            style: TextStyle(
              fontSize: AppTypography.captionSize,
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
