import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/map_screen.dart';
import 'services/location_service.dart';
import 'services/permission_service.dart';
import 'utils/notification_handler.dart';

// Global navigator key for notification-driven navigation
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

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

  // Initialize background location service
  await LocationService.initializeBackgroundService();

  // Handle notification-opened app (terminated state)
  final initialSessionId = await NotificationHandler.getInitialSessionId();

  runApp(SafeAlertApp(initialSessionId: initialSessionId));
}

class SafeAlertApp extends StatelessWidget {
  final String? initialSessionId;

  const SafeAlertApp({super.key, this.initialSessionId});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SafeAlert',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.light(
          primary: Colors.black,
          onPrimary: Colors.white,
          secondary: Colors.black87,
          onSecondary: Colors.white,
          surface: Color(0xFFF5F5F5),
          onSurface: Colors.black,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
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

class _AppRootState extends State<_AppRoot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PermissionService.requestAllOnStartup();
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Loading state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shield_rounded,
                    color: Colors.black,
                    size: 56,
                  ),
                  SizedBox(height: 20),
                  CircularProgressIndicator(
                    color: Colors.black,
                    strokeWidth: 2,
                  ),
                ],
              ),
            ),
          );
        }

        final user = snapshot.data;

        // Not logged in
        if (user == null) {
          return const LoginScreen();
        }

        // Logged in — if we were opened from a notification, go to map
        if (widget.initialSessionId != null &&
            widget.initialSessionId!.isNotEmpty) {
          return MapScreen(sessionId: widget.initialSessionId!);
        }

        // Normal home screen
        return const HomeScreen();
      },
    );
  }
}
