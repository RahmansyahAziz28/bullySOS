import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/sos_session_model.dart';
import '../services/firestore_service.dart';
import '../services/permission_service.dart';
import '../utils/app_theme.dart';
import '../utils/distance_helper.dart';
import '../widgets/location_preview.dart';
import '../widgets/victim_info_card.dart';

/// SOS location screen, WhatsApp-style: shows a static map preview of the
/// victim's live location. Tapping the preview (or "Start Navigation")
/// redirects to the Google Maps app instead of rendering a map in-app.
class MapScreen extends StatefulWidget {
  final String sessionId;

  const MapScreen({super.key, required this.sessionId});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _firestoreService = FirestoreService();

  StreamSubscription<SosSessionModel?>? _sessionSubscription;
  SosSessionModel? _session;
  Position? _responderPosition;

  @override
  void initState() {
    super.initState();
    _listenToSession();
    _getResponderLocation();
  }

  @override
  void dispose() {
    _sessionSubscription?.cancel();
    super.dispose();
  }

  void _listenToSession() {
    _sessionSubscription =
        _firestoreService.streamSosSession(widget.sessionId).listen(
      (session) {
        if (session == null || !mounted) return;
        setState(() => _session = session);
      },
      onError: (e) => debugPrint('[MapScreen] Session stream error: $e'),
    );
  }

  Future<void> _getResponderLocation({bool interactive = false}) async {
    try {
      if (interactive) {
        final ready = await PermissionService.ensureLocationReady(context);
        if (!ready || !mounted) return;
      } else {
        if (!await Geolocator.isLocationServiceEnabled()) return;

        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) return;
        }
        if (permission == LocationPermission.deniedForever) return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (mounted) setState(() => _responderPosition = position);
    } catch (e) {
      debugPrint('[MapScreen] getResponderLocation error: $e');
    }
  }

  /// Try each URI in order; the first one an installed app accepts wins.
  Future<void> _launchFirst(List<Uri> uris) async {
    for (final uri in uris) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (e) {
        debugPrint('[MapScreen] launch $uri failed: $e');
      }
    }
    if (mounted) {
      AppTheme.showSnackbar(
        context,
        'Tidak dapat membuka Google Maps.',
        isError: true,
      );
    }
  }

  /// Open the location as a pin (like tapping a WhatsApp location bubble).
  Future<void> _openInMaps() async {
    final s = _session;
    if (s == null) return;
    final lat = s.latitude, lng = s.longitude;
    final label = Uri.encodeComponent(s.victimName.isEmpty ? 'SOS' : s.victimName);
    await _launchFirst([
      Uri.parse('geo:$lat,$lng?q=$lat,$lng($label)'),
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
    ]);
  }

  /// Start turn-by-turn navigation to the victim.
  Future<void> _openNavigation() async {
    final s = _session;
    if (s == null) return;
    final lat = s.latitude, lng = s.longitude;
    await _launchFirst([
      Uri.parse('google.navigation:q=$lat,$lng&mode=d'),
      Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'),
    ]);
  }

  double? _getDistanceKm() {
    final responder = _responderPosition;
    final victim = _session;
    if (responder == null || victim == null) return null;
    return DistanceHelper.calculateDistanceKm(
      responder.latitude,
      responder.longitude,
      victim.latitude,
      victim.longitude,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final distanceKm = _getDistanceKm();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppTheme.border.withValues(alpha: 0.75),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: (session?.isActive ?? true)
                    ? AppTheme.sosRed
                    : AppTheme.textSecondary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              session?.victimName ?? 'Memuat...',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Perbarui jarak',
            icon:
                const Icon(Icons.my_location_rounded, color: AppTheme.primary),
            onPressed: () => _getResponderLocation(interactive: true),
          ),
        ],
      ),
      body: session == null
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            )
          : ListView(
              padding: const EdgeInsets.only(top: 14, bottom: 24),
              children: [
                if (!session.isActive)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 13),
                    decoration: AppTheme.cardDecoration(
                      radius: 16,
                      borderColor:
                          AppTheme.warningAmber.withValues(alpha: 0.45),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: AppTheme.warningAmber, size: 19),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Sinyal SOS ini telah dihentikan oleh pengirim.',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: LocationPreview(
                    latitude: session.latitude,
                    longitude: session.longitude,
                    title:
                        session.isActive ? 'Lokasi Langsung' : 'Lokasi Terakhir',
                    subtitle:
                        '${session.latitude.toStringAsFixed(5)}, ${session.longitude.toStringAsFixed(5)} · Ketuk untuk buka Google Maps',
                    onTap: _openInMaps,
                  ),
                ),
                VictimInfoCard(
                  session: session,
                  distanceKm: distanceKm,
                  formattedDistance: distanceKm == null
                      ? null
                      : DistanceHelper.formatDistance(distanceKm),
                  onNavigate: _openNavigation,
                ),
              ],
            ),
    );
  }
}
