import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/sos_session_model.dart';
import '../models/user_model.dart';
import '../services/audio_recorder_service.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';
import '../services/firestore_service.dart';
import '../services/location_service.dart';
import '../utils/notification_handler.dart';
import '../widgets/sos_button.dart';
import 'login_screen.dart';
import 'manage_users_view.dart';
import 'map_screen.dart';
import 'sos_list_screen.dart';
import 'verify_email_screen.dart';

// Replace with your FCM Server Key only if using legacy FCM HTTP endpoint
const String kFcmServerKey = 'YOUR_FCM_SERVER_KEY';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  final _fcmService = FcmService();
  final _audioRecorder = AudioRecorderService();

  UserModel? _currentUser;
  bool _isLoadingUser = true;
  bool _isSosActive = false;
  bool _isRecordingAudio = false;
  String? _activeSosSessionId;
  bool _isLoading = false;

  StreamSubscription<List<SosSessionModel>>? _sosAlertSub;
  final Set<String> _knownSessionIds = {};
  bool _initialSessionsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _setupNotifications();
    _setupFcmTokenRefresh();
  }

  @override
  void dispose() {
    _sosAlertSub?.cancel();
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      if (mounted) setState(() => _isLoadingUser = false);
      return;
    }

    try {
      final user = await _firestoreService.getUser(firebaseUser.uid);
      if (!mounted) return;
      final isTestEmail = firebaseUser.email?.endsWith('.test') ?? false;
      if (user?.role == UserRole.siswa &&
          !firebaseUser.emailVerified &&
          !isTestEmail) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const VerifyEmailScreen()),
        );
        return;
      }
      setState(() {
        _currentUser = user;
        _isLoadingUser = false;
      });
      if (user?.role == UserRole.guru) {
        _listenForIncomingSos();
      }
    } catch (e) {
      debugPrint('[Home] loadUser error: $e');
      if (mounted) setState(() => _isLoadingUser = false);
    }
  }

  void _setupNotifications() {
    NotificationHandler.onMessageOpenedApp((sessionId) {
      if (mounted && sessionId.isNotEmpty) {
        _navigateToMap(sessionId);
      }
    });
  }

  void _setupFcmTokenRefresh() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _fcmService.listenForTokenRefresh(uid);
    }
  }

  /// Guru listens to Firestore for incoming SOS sessions and fires a local notification
  void _listenForIncomingSos() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _sosAlertSub != null) return;

    _sosAlertSub = _firestoreService.streamActiveSosSessions().listen(
      (sessions) {
        final activeIds = sessions.map((s) => s.sessionId).toSet();

        if (!_initialSessionsLoaded) {
          _knownSessionIds.addAll(activeIds);
          _initialSessionsLoaded = true;
          return;
        }

        for (final session in sessions) {
          if (session.victimUid != currentUid &&
              !_knownSessionIds.contains(session.sessionId)) {
            final name =
                session.victimName.isEmpty ? 'Siswa' : session.victimName;
            final kelas =
                session.victimClass.isEmpty ? '' : ' (${session.victimClass})';
            NotificationHandler.showSosAlertNotification(
              sessionId: session.sessionId,
              body: '$name$kelas membutuhkan bantuan! Tap untuk lihat lokasi.',
            );
          }
        }

        _knownSessionIds
          ..clear()
          ..addAll(activeIds);
      },
      onError: (e) => debugPrint('[Home] Incoming SOS listener error: $e'),
    );
  }

  Future<void> _toggleSos() async {
    if (_isLoading) return;

    if (_isSosActive) {
      await _cancelSos();
    } else {
      await _activateSos();
    }
  }

  Future<void> _activateSos() async {
    setState(() => _isLoading = true);

    try {
      // 1. Get current location
      final position = await LocationService.getCurrentPosition();
      if (position == null) {
        _showSnackbar('Gagal mendapatkan lokasi. Aktifkan GPS.', isError: true);
        return;
      }

      final user = _currentUser;
      if (user == null) {
        _showSnackbar('Data user belum dimuat. Coba restart aplikasi.',
            isError: true);
        return;
      }

      // 2. Create SOS session in Firestore with student & parent contact info
      final sessionId = await _firestoreService.createSosSession(
        victimUid: user.uid,
        victimName: user.name,
        victimPhone: user.phone,
        victimParentPhone1: user.parentPhone1,
        victimParentPhone2: user.parentPhone2,
        victimClass: user.studentClass,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      // 3. Start local audio recording automatically
      final recordedPath = await _audioRecorder.startRecording(sessionId);

      setState(() {
        _isSosActive = true;
        _activeSosSessionId = sessionId;
        _isRecordingAudio = recordedPath != null;
      });

      // 4. Start background GPS tracking
      await LocationService.startBackgroundTracking(
        sessionId: sessionId,
        onLocationUpdate: (lat, lng) {
          _firestoreService.updateSosLocation(
            sessionId: sessionId,
            latitude: lat,
            longitude: lng,
          );
        },
      );

      // 5. Optional legacy FCM multicast if configured
      if (kFcmServerKey != 'YOUR_FCM_SERVER_KEY' && kFcmServerKey.isNotEmpty) {
        await _fcmService.sendSosNotificationToAll(
          victimUid: user.uid,
          victimName: user.name,
          sessionId: sessionId,
          serverKey: kFcmServerKey,
        );
      }

      _showSnackbar(
        recordedPath != null
            ? '🚨 SOS aktif & rekaman suara dimulai!'
            : '🚨 SOS aktif! (Izin mikrofon belum diberikan)',
      );
    } catch (e) {
      debugPrint('[Home] activateSos error: $e');
      await _audioRecorder.stopRecording();
      _showSnackbar('Gagal mengaktifkan SOS. Coba lagi.', isError: true);
      setState(() {
        _isSosActive = false;
        _isRecordingAudio = false;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _cancelSos() async {
    setState(() => _isLoading = true);

    try {
      if (_activeSosSessionId != null) {
        await _firestoreService.deactivateSosSession(_activeSosSessionId!);
      }
      await LocationService.stopBackgroundTracking();
      final savedAudioPath = await _audioRecorder.stopRecording();

      setState(() {
        _isSosActive = false;
        _isRecordingAudio = false;
        _activeSosSessionId = null;
      });

      _showSnackbar(
        savedAudioPath != null
            ? 'SOS dibatalkan. Rekaman disimpan: $savedAudioPath'
            : 'SOS dibatalkan. Tetap aman!',
      );
    } catch (e) {
      debugPrint('[Home] cancelSos error: $e');
      _showSnackbar('Gagal membatalkan SOS.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      if (_isSosActive) await _cancelSos();
      await _authService.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (e) {
      _showSnackbar('Gagal keluar akun.', isError: true);
    }
  }

  void _navigateToMap(String sessionId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MapScreen(sessionId: sessionId)),
    );
  }

  void _navigateToSosList() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SosListScreen()),
    );
  }

  void _showSnackbar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        action: isError
            ? null
            : _isSosActive
                ? SnackBarAction(
                    label: 'Lihat Lokasi',
                    textColor: Colors.white,
                    onPressed: () {
                      if (_activeSosSessionId != null) {
                        _navigateToMap(_activeSosSessionId!);
                      }
                    },
                  )
                : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = _currentUser?.role ?? UserRole.siswa;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.shield_rounded, color: Colors.black, size: 22),
            const SizedBox(width: 8),
            const Text(
              'SafeAlert',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
            if (!_isLoadingUser) ...[
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  UserRole.label(role),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (role == UserRole.guru)
            IconButton(
              icon: const Icon(Icons.warning_amber_rounded,
                  color: Colors.black87),
              tooltip: 'Daftar SOS Aktif',
              onPressed: _navigateToSosList,
            ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.black87),
            tooltip: 'Keluar',
            onPressed: _signOut,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoadingUser
            ? const Center(
                child: CircularProgressIndicator(color: Colors.black),
              )
            : _buildRoleBody(role),
      ),
    );
  }

  Widget _buildRoleBody(String role) {
    switch (role) {
      case UserRole.superAdmin:
        return const ManageUsersView(targetRole: UserRole.admin);
      case UserRole.admin:
        return const ManageUsersView(targetRole: UserRole.guru);
      case UserRole.guru:
        return _buildGuruBody();
      case UserRole.siswa:
      default:
        return _buildSiswaBody();
    }
  }

  Widget _buildSiswaBody() {
    return Column(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildGreeting(),
              const SizedBox(height: 52),
              SosButton(
                isActive: _isSosActive,
                onDoubleTap: _isLoading ? () {} : _toggleSos,
              ),
              const SizedBox(height: 36),
              if (_isLoading)
                const CircularProgressIndicator(
                  color: Colors.black,
                  strokeWidth: 2,
                ),
              if (_isSosActive && _isRecordingAudio)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD32F2F).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.mic, color: Color(0xFFD32F2F), size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Merekam suara secara lokal...',
                        style:
                            TextStyle(color: Color(0xFFD32F2F), fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _buildStatusBar(),
      ],
    );
  }

  Widget _buildGuruBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(
            'Halo, ${_currentUser?.name ?? 'Guru'}',
            style: const TextStyle(
              color: Colors.black,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Pantau sinyal SOS siswa secara real-time',
            style: TextStyle(
              color: Colors.black.withValues(alpha: 0.6),
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: StreamBuilder<List<SosSessionModel>>(
            stream: _firestoreService.streamActiveSosSessions(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.black),
                );
              }
              if (snapshot.hasError) {
                return const Center(
                  child: Text(
                    'Gagal memuat sinyal SOS.',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                );
              }
              final sessions = snapshot.data ?? [];
              if (sessions.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        size: 56,
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.8),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Belum ada sinyal SOS aktif',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Notifikasi akan muncul otomatis saat siswa mengirim SOS.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.black.withValues(alpha: 0.55),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: sessions.length,
                itemBuilder: (context, index) {
                  final s = sessions[index];
                  final timeStr =
                      DateFormat('HH:mm:ss').format(s.timestamp.toLocal());
                  return Card(
                    color: const Color(0xFFF7F7F7),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: const Color(0xFFD32F2F).withValues(alpha: 0.35),
                      ),
                    ),
                    child: ListTile(
                      onTap: () => _navigateToMap(s.sessionId),
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFD32F2F),
                        child: Icon(Icons.warning_rounded, color: Colors.white),
                      ),
                      title: Text(
                        s.victimClass.isEmpty
                            ? s.victimName
                            : '${s.victimName} (${s.victimClass})',
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Update $timeStr · Tap untuk lokasi & kontak wali',
                        style: const TextStyle(
                            color: Colors.black54, fontSize: 12),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.black45,
                        size: 16,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGreeting() {
    final name = _currentUser?.name ?? 'Siswa';
    final kelas = _currentUser?.studentClass ?? '';
    return Column(
      children: [
        Text(
          'Halo, $name',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 26,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (kelas.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Kelas $kelas',
            style: TextStyle(
              color: Colors.black.withValues(alpha: 0.6),
              fontSize: 13,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          _isSosActive
              ? 'Lokasi & suara sedang direkam'
              : 'Klik tombol 2x secara cepat untuk kirim SOS',
          style: TextStyle(
            color: Colors.black.withValues(alpha: 0.55),
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      color: _isSosActive
          ? const Color(0xFFD32F2F).withValues(alpha: 0.15)
          : Colors.transparent,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isSosActive
                  ? const Color(0xFFD32F2F)
                  : const Color(0xFF2E7D32),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _isSosActive
                ? 'SOS Aktif – Berbagi lokasi & rekam suara'
                : 'Aman – Tekan 2x saat darurat',
            style: TextStyle(
              color: _isSosActive
                  ? const Color(0xFFD32F2F)
                  : Colors.black.withValues(alpha: 0.6),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
