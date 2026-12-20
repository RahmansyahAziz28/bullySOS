import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/map_screen.dart';
import 'services/location_service.dart';
import 'services/permission_service.dart';
import 'utils/app_theme.dart';
import 'utils/notification_handler.dart';

// Global navigator key for notification-driven navigation
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  String? initialSessionId;

  if (!kIsWeb) {
    // Register background FCM handler (must be top-level function)
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Set up notification handlers and channels before background service starts
    await NotificationHandler.initialize(
      onNotificationTap: (sessionId) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => MapScreen(sessionId: sessionId)),
        );
      },
    );

    // Initialize background service
    await LocationService.initializeBackgroundService();

    // Handle notification-opened app (terminated state)
    initialSessionId = await NotificationHandler.getInitialSessionId();
  }

  runApp(SafeAlertApp(initialSessionId: initialSessionId));
}

class SafeAlertApp extends StatelessWidget {
  final String? initialSessionId;

  const SafeAlertApp({super.key, this.initialSessionId});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SYLVA',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _AppRoot(initialSessionId: initialSessionId),
    );
  }
}

class _AppRoot extends StatefulWidget {
  final String? initialSessionId;

  const _AppRoot({this.initialSessionId});

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> with WidgetsBindingObserver {
  bool _checkingPermission = true;
  bool _notificationAllowed = false;
  late final Stream<User?> _authStream;

  @override
  void initState() {
    super.initState();
    _authStream = FirebaseAuth.instance.authStateChanges();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNotificationStatus();
    }
  }

  Future<void> _initPermissions() async {
    final granted = await PermissionService.requestAllOnStartup();
    if (!mounted) return;
    setState(() {
      _notificationAllowed = granted;
      _checkingPermission = false;
    });
  }

  Future<void> _refreshNotificationStatus() async {
    final granted = await PermissionService.isNotificationGranted();
    if (!mounted) return;
    setState(() {
      _notificationAllowed = granted;
      _checkingPermission = false;
    });
  }

  Future<void> _requestNotificationMandatory() async {
    final granted = await PermissionService.ensureNotificationPermission();
    if (!mounted) return;
    setState(() => _notificationAllowed = granted);
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingPermission) {
      return const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child:
              CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2),
        ),
      );
    }

    if (!_notificationAllowed) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: const BoxDecoration(
                    color: AppTheme.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: AppTheme.primary,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Izin Notifikasi Wajib Aktif',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Aplikasi SYLVA mewajibkan izin notifikasi untuk menerima peringatan darurat SOS. Pilih "Selalu Izinkan" / "Izinkan" pada dialog izin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _requestNotificationMandatory,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Izinkan Notifikasi',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return StreamBuilder<User?>(
      stream: _authStream,
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data ?? FirebaseAuth.instance.currentUser;

        if (snapshot.connectionState == ConnectionState.waiting && user == null) {
          return Scaffold(
            backgroundColor: AppTheme.background,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/images/logoApp.png',
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const CircularProgressIndicator(
                    color: AppTheme.primary,
                    strokeWidth: 2,
                  ),
                ],
              ),
            ),
          );
        }

        if (user == null) {
          return const LoginScreen();
        }

        if (widget.initialSessionId != null &&
            widget.initialSessionId!.isNotEmpty) {
          return MapScreen(sessionId: widget.initialSessionId!);
        }

        return const HomeScreen();
      },
    );
  }
}
