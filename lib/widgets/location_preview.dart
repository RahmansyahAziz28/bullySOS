import 'dart:math';

import 'package:material_ui/material_ui.dart';
import '../utils/app_theme.dart';

/// WhatsApp-style static location preview.
///
/// Renders a non-interactive map snapshot (OpenStreetMap tiles, no API key
/// required) centred on [latitude]/[longitude] with a pin, plus a footer.
/// The whole card is tappable via [onTap] (e.g. redirect to Google Maps).
class LocationPreview extends StatelessWidget {
  final double latitude;
  final double longitude;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double height;
  final int zoom;

  const LocationPreview({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.height = 180,
    this.zoom = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: height,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _StaticMap(lat: latitude, lng: longitude, zoom: zoom),
                  // Pin, tip anchored at the exact centre.
                  const Align(
                    alignment: Alignment.center,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 40),
                      child: Icon(
                        Icons.location_on,
                        color: Color(0xFFD32F2F),
                        size: 40,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                      ),
                    ),
                  ),
                  // Required OSM attribution.
                  Positioned(
                    right: 4,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      color: Colors.white70,
                      child: const Text(
                        '© OpenStreetMap',
                        style: TextStyle(fontSize: 9, color: Colors.black87),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      color: AppTheme.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.open_in_new_rounded,
                      color: AppTheme.primary, size: 18),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lays out a 3x3 block of 256px slippy-map tiles so that (lat, lng) lands
/// exactly in the centre of the available box.
class _StaticMap extends StatelessWidget {
  final double lat;
  final double lng;
  final int zoom;

  const _StaticMap({required this.lat, required this.lng, required this.zoom});

  static const double _tileSize = 256;

  @override
  Widget build(BuildContext context) {
    final n = pow(2, zoom).toDouble();
    final clampedLat = lat.clamp(-85.0511, 85.0511);
    final latRad = clampedLat * pi / 180;
    final fx = (lng + 180) / 360 * n;
    final fy = (1 - log(tan(latRad) + 1 / cos(latRad)) / pi) / 2 * n;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final cx = fx.floor();
        final cy = fy.floor();
        final maxIndex = n.toInt();

        final tiles = <Widget>[];
        for (var dx = -2; dx <= 2; dx++) {
          for (var dy = -1; dy <= 1; dy++) {
            final tx = (cx + dx) % maxIndex; // wrap around the antimeridian
            final ty = cy + dy;
            if (ty < 0 || ty >= maxIndex) continue;
            tiles.add(Positioned(
              left: (cx + dx - fx) * _tileSize + w / 2,
              top: (ty - fy) * _tileSize + h / 2,
              width: _tileSize,
              height: _tileSize,
              child: Image.network(
                'https://tile.openstreetmap.org/$zoom/$tx/$ty.png',
                headers: const {'User-Agent': 'id.safealert.bullyfy'},
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFFE5E5E5)),
              ),
            ));
          }
        }

        return ClipRect(
          child: ColoredBox(
            color: const Color(0xFFE5E5E5),
            child: Stack(clipBehavior: Clip.hardEdge, children: tiles),
          ),
        );
      },
    );
  }
}
