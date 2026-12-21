import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/sos_session_model.dart';
import '../models/user_model.dart';
import '../services/audio_recorder_service.dart';
import '../services/auth_service.dart';
import '../services/email_otp_service.dart';
import '../services/fcm_service.dart';
import '../services/firestore_service.dart';
import '../services/location_service.dart';
import '../services/permission_service.dart';
import '../utils/app_theme.dart';
import '../utils/notification_handler.dart';
import '../widgets/modern_ui.dart';
import '../widgets/sos_button.dart';
import 'activity_history_view.dart';
import 'annual_reset_view.dart';
import 'bully_report_view.dart';
import 'guru_verification_view.dart';
import 'login_screen.dart';
import 'manage_admins_view.dart';
import 'manage_students_view.dart';
import 'map_screen.dart';
import 'student_verification_view.dart';
import 'super_admin_view.dart';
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
  int _navIndex = 0;
  int _sosPage = 0;
  static const int _sosPageSize = 10;
  final _sosSearchCtrl = TextEditingController();
  String _sosSearchQuery = '';

  StreamSubscription<UserModel?>? _userSub;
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
    _userSub?.cancel();
    _sosAlertSub?.cancel();
    _sosSearchCtrl.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  void _loadUser() {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      if (mounted) setState(() => _isLoadingUser = false);
      return;
    }

    _userSub?.cancel();
    _userSub = _firestoreService.streamUser(firebaseUser.uid).listen(
      (user) {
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

        final previousSchool = _currentUser?.schoolName ?? '';
        final previousVerified = _currentUser?.isVerifiedByTeacher ?? false;

        setState(() {
          _currentUser = user;
          _isLoadingUser = false;
        });

        if (user?.role == UserRole.guru && user?.isVerifiedByTeacher == true) {
          if (_sosAlertSub == null ||
              previousSchool != user!.schoolName ||
              !previousVerified) {
            _sosAlertSub?.cancel();
            _sosAlertSub = null;
            _initialSessionsLoaded = false;
            _knownSessionIds.clear();
            _listenForIncomingSos(guruSchoolName: user!.schoolName);
            LocationService.startGuruMonitor(
              firebaseUser.uid,
              schoolName: user.schoolName,
            );
          }
        }
      },
      onError: (e) {
        debugPrint('[Home] streamUser error: $e');
        if (mounted) setState(() => _isLoadingUser = false);
      },
    );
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

  /// Guru listens to Firestore for incoming SOS sessions in the same school
  void _listenForIncomingSos({String guruSchoolName = ''}) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || guruSchoolName.isEmpty || _sosAlertSub != null) {
      return;
    }

    _sosAlertSub = _firestoreService.streamActiveSosSessions().listen(
      (sessions) {
        final filtered = guruSchoolName.isEmpty
            ? sessions
            : sessions
                .where((s) =>
                    s.schoolName.toLowerCase() == guruSchoolName.toLowerCase())
                .toList();
        final activeIds = filtered.map((s) => s.sessionId).toSet();

        if (!_initialSessionsLoaded) {
          _knownSessionIds.addAll(activeIds);
          _initialSessionsLoaded = true;
          return;
        }

        for (final session in filtered) {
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
    final user = _currentUser;
    if (user == null) {
      _showSnackbar('Data user belum dimuat. Coba restart aplikasi.',
          isError: true);
      return;
    }

    if (user.verificationStatus == 'rejected') {
      _showSnackbar(
        'Akun Anda ditolak dan tidak dapat mengirim sinyal SOS.',
        isError: true,
      );
      return;
    }

    // Re-check & re-request GPS + location permission before activating SOS
    final locationReady = await PermissionService.ensureLocationReady(
      context,
      requestBackground: true,
    );
    if (!locationReady || !mounted) {
      _showSnackbar(
        'Aktifkan lokasi (GPS) dan izinkan akses lokasi untuk mengirim SOS.',
        isError: true,
      );
      return;
    }

    // Re-check & re-request microphone permission for automatic audio recording
    final micGranted = await PermissionService.ensureMicrophonePermission(
      context,
    );
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      // 1. Get current location
      final position = await LocationService.getCurrentPosition();
      if (position == null) {
        _showSnackbar('Gagal mendapatkan lokasi. Pastikan GPS aktif.',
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
        schoolName: user.schoolName,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      // 3. Start local audio recording automatically when microphone is granted
      final recordedPath =
          micGranted ? await _audioRecorder.startRecording(sessionId) : null;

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
            ? 'SOS aktif & rekaman suara dimulai!'
            : 'SOS aktif! (Izin mikrofon belum diberikan)',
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
            ? 'SOS telah dihentikan & rekaman suara disimpan di $savedAudioPath'
            : 'SOS telah dihentikan.',
      );
    } catch (e) {
      debugPrint('[Home] cancelSos error: $e');
      _showSnackbar('Gagal menghentikan SOS.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signOut() async {
    try {
      if (_isSosActive) await _cancelSos();
      if (_currentUser?.role == UserRole.guru) {
        await LocationService.stopBackgroundTracking();
      }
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

  void _showSnackbar(String message, {bool isError = false}) {
    if (!mounted) return;
    AppTheme.showSnackbar(
      context,
      message,
      isError: isError,
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = _currentUser?.role ?? UserRole.siswa;
    final destinations = _buildNavDestinations(role);
    final safeIndex = _navIndex.clamp(0, destinations.length - 1);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        titleSpacing: 16,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppTheme.border.withValues(alpha: 0.75),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.16),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/logoApp.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Text(
                        'SYLVA',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      if (!_isLoadingUser) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Text(
                            UserRole.label(role),
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (!_isLoadingUser &&
                      (_currentUser?.name.isNotEmpty ?? false))
                    Text(
                      _currentUser!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              icon: const Icon(Icons.logout_rounded,
                  color: AppTheme.textSecondary, size: 21),
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppTheme.border),
                ),
              ),
              tooltip: 'Keluar',
              onPressed: _signOut,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoadingUser
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              )
            : _buildRoleBody(role, safeIndex),
      ),
      bottomNavigationBar: _isLoadingUser
          ? null
          : Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                border: Border(
                  top: BorderSide(color: AppTheme.border.withValues(alpha: 0.85)),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryDark.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: NavigationBar(
                selectedIndex: safeIndex,
                backgroundColor: AppTheme.surface,
                indicatorColor: AppTheme.primarySoft,
                elevation: 0,
                height: 70,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                onDestinationSelected: (i) => setState(() => _navIndex = i),
                destinations: destinations,
              ),
            ),
    );
  }

  List<NavigationDestination> _buildNavDestinations(String role) {
    switch (role) {
      case UserRole.superAdmin:
        return const [
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school_rounded, color: AppTheme.primary),
            label: 'Sekolah',
          ),
          NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings_rounded,
                color: AppTheme.primary),
            label: 'Admin',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded, color: AppTheme.primary),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.restart_alt_outlined),
            selectedIcon:
                Icon(Icons.restart_alt_rounded, color: AppTheme.primary),
            label: 'Reset',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary),
            label: 'Akun',
          ),
        ];
      case UserRole.admin:
        return const [
          NavigationDestination(
            icon: Icon(Icons.verified_user_outlined),
            selectedIcon:
                Icon(Icons.verified_user_rounded, color: AppTheme.primary),
            label: 'Verifikasi',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups_rounded, color: AppTheme.primary),
            label: 'Siswa',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history_rounded, color: AppTheme.primary),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary),
            label: 'Akun',
          ),
        ];
      case UserRole.guru:
        return const [
          NavigationDestination(
            icon: Icon(Icons.emergency_outlined),
            selectedIcon:
                Icon(Icons.emergency_rounded, color: AppTheme.primary),
            label: 'SOS',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon:
                Icon(Icons.assignment_rounded, color: AppTheme.primary),
            label: 'Laporan',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon:
                Icon(Icons.fact_check_rounded, color: AppTheme.primary),
            label: 'Verifikasi',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary),
            label: 'Akun',
          ),
        ];
      case UserRole.siswa:
      default:
        return const [
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield_rounded, color: AppTheme.primary),
            label: 'SOS',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon:
                Icon(Icons.assignment_rounded, color: AppTheme.primary),
            label: 'Laporan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary),
            label: 'Akun',
          ),
        ];
    }
  }

  Widget _buildRoleBody(String role, int index) {
    switch (role) {
      case UserRole.superAdmin:
        if (index == 0) return const SuperAdminView();
        if (index == 1) return ManageAdminsView(superAdmin: _currentUser);
        if (index == 2) return const ActivityHistoryView();
        if (index == 3) {
          return _currentUser != null
              ? AnnualResetView(superAdmin: _currentUser!)
              : const SizedBox.shrink();
        }
        return _buildSuperAdminAkunTab(isSuperAdmin: true);
      case UserRole.admin:
        return StreamBuilder<bool>(
          stream: _firestoreService
              .streamIsSchoolActive(_currentUser?.schoolName ?? ''),
          initialData: true,
          builder: (context, schoolSnap) {
            final schoolActive = schoolSnap.data ?? false;
            final adminActive = _currentUser?.isActive ?? true;
            if (index == 3) {
              return _buildSuperAdminAkunTab(isSuperAdmin: false);
            }
            if (!adminActive) {
              return _buildAdminDeactivatedNotice();
            }
            if (!schoolActive) {
              return _buildInactiveSchoolNotice(isGuru: true);
            }
            if (index == 1) {
              return _currentUser != null
                  ? ManageStudentsView(admin: _currentUser!)
                  : const SizedBox.shrink();
            }
            if (index == 2) {
              return ActivityHistoryView(
                schoolFilter: _currentUser?.schoolName,
              );
            }
            return _currentUser != null
                ? GuruVerificationView(
                    superAdmin: _currentUser!,
                    schoolFilter: _currentUser!.schoolName,
                  )
                : const SizedBox.shrink();
          },
        );
      case UserRole.guru:
        return StreamBuilder<bool>(
          stream: _firestoreService
              .streamIsSchoolActive(_currentUser?.schoolName ?? ''),
          initialData: true,
          builder: (context, schoolSnap) {
            final schoolActive = schoolSnap.data ?? false;
            final guruVerified = _currentUser?.isVerifiedByTeacher ?? false;
            final canUseGuruFeatures = schoolActive && guruVerified;

            Widget lockedWidget() => !guruVerified
                ? _buildGuruUnverifiedNotice()
                : _buildInactiveSchoolNotice(isGuru: true);

            if (index == 3) return _buildAkunTab(isGuru: true);
            if (!canUseGuruFeatures) return lockedWidget();
            if (index == 0) return _buildGuruBody();
            if (index == 1) {
              return _currentUser != null
                  ? BullyReportView(user: _currentUser!)
                  : const SizedBox.shrink();
            }
            return _currentUser != null
                ? StudentVerificationView(guru: _currentUser!)
                : const SizedBox.shrink();
          },
        );
      case UserRole.siswa:
      default:
        return StreamBuilder<bool>(
          stream: _firestoreService
              .streamIsSchoolActive(_currentUser?.schoolName ?? ''),
          initialData: true,
          builder: (context, schoolSnap) {
            final schoolActive = schoolSnap.data ?? false;
            final isDeactivated = !(_currentUser?.isActive ?? true);
            final isRejected = _currentUser?.verificationStatus == 'rejected';
            if (index == 2) return _buildAkunTab(isGuru: false);
            if (isDeactivated) return _buildSiswaDeactivatedNotice();
            if (isRejected) return _buildSiswaRejectedNotice();
            if (!schoolActive) return _buildInactiveSchoolNotice(isGuru: false);
            if (index == 0) return _buildSiswaBody();
            return _currentUser != null
                ? BullyReportView(user: _currentUser!)
                : const SizedBox.shrink();
          },
        );
    }
  }

  Widget _buildAdminDeactivatedNotice() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: ModernEmptyState(
          icon: Icons.admin_panel_settings_outlined,
          accentColor: AppTheme.sosRed,
          title: 'Akun Admin Dinonaktifkan',
          subtitle:
              'Akun Admin Sekolah Anda telah dinonaktifkan oleh Super Admin. Hubungi Super Admin untuk informasi lebih lanjut.',
        ),
      ),
    );
  }

  Widget _buildSiswaDeactivatedNotice() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: ModernEmptyState(
          icon: Icons.person_off_rounded,
          accentColor: AppTheme.sosRed,
          title: 'Akun Anda Dinonaktifkan',
          subtitle:
              'Akun Anda telah dinonaktifkan oleh Admin Sekolah. Akun terkunci dan tidak dapat diaktifkan sendiri. Hubungi Admin Sekolah jika diperlukan.',
        ),
      ),
    );
  }

  Widget _buildSiswaRejectedNotice() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: const ModernEmptyState(
          icon: Icons.block_rounded,
          accentColor: AppTheme.sosRed,
          title: 'Akun Anda Ditolak',
          subtitle:
              'Verifikasi data akun Anda ditolak oleh Guru. Anda tidak dapat meminta pertolongan SOS maupun mengirim laporan bullying.',
        ),
      ),
    );
  }

  Widget _buildGuruUnverifiedNotice() {
    final isRejected = _currentUser?.verificationStatus == 'rejected';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ModernEmptyState(
          icon: isRejected
              ? Icons.cancel_outlined
              : Icons.hourglass_top_rounded,
          accentColor: isRejected ? AppTheme.sosRed : AppTheme.warningAmber,
          title: isRejected
              ? 'Akun Guru Ditolak'
              : 'Menunggu Verifikasi Admin Sekolah',
          subtitle: isRejected
              ? 'Verifikasi akun guru Anda ditolak oleh Admin Sekolah. Hubungi Admin Sekolah untuk info lebih lanjut.'
              : 'Akun guru Anda sedang menunggu verifikasi dari Admin Sekolah sebelum dapat menerima sinyal SOS atau memverifikasi siswa.',
        ),
      ),
    );
  }

  Widget _buildInactiveSchoolNotice({required bool isGuru}) {
    final school = _currentUser?.schoolName ?? '';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ModernEmptyState(
          icon: Icons.domain_disabled_rounded,
          accentColor: AppTheme.sosRed,
          title: 'Sekolah Tidak Tersedia',
          subtitle: isGuru
              ? 'Sekolah "${school.isEmpty ? '-' : school}" sedang dinonaktifkan oleh Super Admin. Buka tab Akun untuk pindah sekolah agar dapat menerima sinyal SOS atau memverifikasi siswa.'
              : 'Sekolah "${school.isEmpty ? '-' : school}" sedang dinonaktifkan. Buka tab Akun untuk mengganti sekolah agar dapat mengirim SOS atau laporan.',
        ),
      ),
    );
  }

  Widget _buildSiswaBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        _buildGreeting(),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
          decoration: AppTheme.cardDecoration(
            radius: 26,
            borderColor: _isSosActive
                ? AppTheme.sosRed.withValues(alpha: 0.35)
                : null,
          ),
          child: Column(
            children: [
              SosButton(
                isActive: _isSosActive,
                onDoubleTap: _isLoading ? () {} : _toggleSos,
              ),
              const SizedBox(height: 24),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: CircularProgressIndicator(
                    color: AppTheme.primary,
                    strokeWidth: 2,
                  ),
                ),
              if (_isSosActive && _isRecordingAudio) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.sosRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.sosRed.withValues(alpha: 0.25),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.mic_rounded,
                          color: AppTheme.sosRed, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Merekam suara secara lokal...',
                        style: TextStyle(
                          color: AppTheme.sosRed,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                _isSosActive
                    ? 'Tekan 2x lagi untuk menghentikan sinyal SOS'
                    : 'Tekan tombol SOS 2x secara cepat saat darurat',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildStatusBar(),
      ],
    );
  }

  Widget _buildGuruBody() {
    final guruSchool = _currentUser?.schoolName ?? '';

    return StreamBuilder<Set<String>>(
      stream: _firestoreService.streamRejectedStudentUids(guruSchool),
      initialData: const <String>{},
      builder: (context, rejectedSnap) {
        final rejectedUids = rejectedSnap.data ?? const <String>{};

        return StreamBuilder<List<SosSessionModel>>(
          stream: _firestoreService.streamAllSosSessions(),
          builder: (context, snapshot) {
            final allSessions = snapshot.data ?? [];
            final sessions = guruSchool.isEmpty
                ? <SosSessionModel>[]
                : allSessions
                    .where((s) =>
                        s.schoolName.toLowerCase() ==
                            guruSchool.toLowerCase() &&
                        !rejectedUids.contains(s.victimUid))
                    .toList();
            final activeCount = sessions.where((s) => s.isActive).length;
            final q = _sosSearchQuery.trim().toLowerCase();
            final filteredSessions = q.isEmpty
                ? sessions
                : sessions.where((s) {
                    final dateStr = DateFormat('dd MMM yyyy, HH:mm:ss')
                        .format(s.timestamp.toLocal())
                        .toLowerCase();
                    final statusStr = s.isActive ? 'aktif' : 'selesai';
                    return s.victimName.toLowerCase().contains(q) ||
                        s.victimClass.toLowerCase().contains(q) ||
                        statusStr.contains(q) ||
                        dateStr.contains(q);
                  }).toList();
            final totalPages =
                (filteredSessions.length / _sosPageSize).ceil().clamp(1, 999999);
            final safePage = _sosPage.clamp(0, totalPages - 1);
            final startIndex = safePage * _sosPageSize;
            final endIndex =
                (startIndex + _sosPageSize).clamp(0, filteredSessions.length);
            final pageSessions = filteredSessions.isEmpty
                ? <SosSessionModel>[]
                : filteredSessions.sublist(startIndex, endIndex);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                ModernHeroBanner(
                  icon: activeCount > 0
                      ? Icons.emergency_share_rounded
                      : Icons.shield_outlined,
                  colors: activeCount > 0
                      ? const [Color(0xFFB71C1C), AppTheme.sosRed, Color(0xFFEF5350)]
                      : null,
                  title: 'Monitoring Sinyal SOS',
                  subtitle: guruSchool.isEmpty
                      ? 'Sekolah belum diatur'
                      : guruSchool,
                  bottom: Row(
                    children: [
                      _heroStatChip(
                        icon: Icons.warning_amber_rounded,
                        label: '$activeCount Aktif',
                      ),
                      const SizedBox(width: 8),
                      _heroStatChip(
                        icon: Icons.history_rounded,
                        label: '${sessions.length} Total Riwayat',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _sosSearchCtrl,
                  onChanged: (val) => setState(() {
                    _sosSearchQuery = val;
                    _sosPage = 0;
                  }),
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Cari nama siswa, kelas, tanggal, atau status...',
                    hintStyle: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13.5,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    suffixIcon: _sosSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.textSecondary,
                              size: 18,
                            ),
                            onPressed: () {
                              _sosSearchCtrl.clear();
                              setState(() {
                                _sosSearchQuery = '';
                                _sosPage = 0;
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppTheme.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppTheme.primary, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ModernSectionHeader(
                  title: 'Riwayat Sinyal SOS',
                  trailing: Text(
                    filteredSessions.isEmpty
                        ? '0 data'
                        : '${startIndex + 1}–$endIndex dari ${filteredSessions.length}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    ),
                  )
                else if (snapshot.hasError)
                  const ModernEmptyState(
                    icon: Icons.error_outline_rounded,
                    accentColor: AppTheme.sosRed,
                    title: 'Gagal Memuat Sinyal SOS',
                    subtitle: 'Periksa koneksi internet lalu coba kembali.',
                  )
                else if (sessions.isEmpty)
                  const ModernEmptyState(
                    icon: Icons.verified_user_outlined,
                    title: 'Situasi Sekolah Aman',
                    subtitle:
                        'Belum ada riwayat sinyal SOS. Notifikasi akan muncul otomatis saat siswa mengirim SOS.',
                  )
                else if (filteredSessions.isEmpty)
                  ModernEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Tidak Ada Hasil',
                    subtitle:
                        'Tidak ditemukan riwayat SOS yang cocok dengan "$_sosSearchQuery".',
                  )
                else ...[
                  ...pageSessions.map((s) {
                    final dateTimeStr = DateFormat('dd MMM yyyy, HH:mm:ss')
                        .format(s.timestamp.toLocal());
                    final active = s.isActive;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: AppTheme.cardDecoration(
                        radius: 18,
                        borderColor: active
                            ? AppTheme.sosRed.withValues(alpha: 0.45)
                            : null,
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        onTap: () => _navigateToMap(s.sessionId),
                        leading: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: active
                                ? AppTheme.sosRed
                                : AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            active
                                ? Icons.warning_rounded
                                : Icons.history_rounded,
                            color: active ? Colors.white : AppTheme.primary,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.victimClass.isEmpty
                                    ? s.victimName
                                    : '${s.victimName} (${s.victimClass})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppTheme.sosRed.withValues(alpha: 0.12)
                                    : AppTheme.primarySoft,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                active ? 'AKTIF' : 'SELESAI',
                                style: TextStyle(
                                  color: active
                                      ? AppTheme.sosRed
                                      : AppTheme.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '$dateTimeStr · Tap untuk lokasi & kontak',
                            style: const TextStyle(
                                color: AppTheme.textSecondary, fontSize: 12),
                          ),
                        ),
                        trailing: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: AppTheme.primary,
                            size: 14,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (totalPages > 1)
                    _buildSosPaginationBar(
                      currentPage: safePage,
                      totalPages: totalPages,
                    ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSosPaginationBar({
    required int currentPage,
    required int totalPages,
  }) {
    final canPrev = currentPage > 0;
    final canNext = currentPage < totalPages - 1;

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: AppTheme.cardDecoration(radius: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton.icon(
            onPressed: canPrev
                ? () => setState(() => _sosPage = currentPage - 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            label: const Text('Sebelumnya'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              textStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Hal ${currentPage + 1} / $totalPages',
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: canNext
                ? () => setState(() => _sosPage = currentPage + 1)
                : null,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
            label: const Text('Berikutnya'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              textStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStatChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showChangeClassDialog() async {
    final user = _currentUser;
    if (user == null || !user.isActive) return;

    final schoolLevel = await _firestoreService
        .streamSchoolLevel(user.schoolName)
        .first;
    if (!mounted) return;

    final grades = SchoolLevel.gradesFor(schoolLevel);
    int? selectedGrade = grades.contains(user.gradeNumber)
        ? user.gradeNumber
        : grades.first;

    // Extract existing jurusan/rombel suffix for SMA (e.g. "11 RPL 1" -> "RPL 1")
    final existingDetail = user.studentClass
        .trim()
        .replaceFirst(RegExp(r'^(1[0-2]|[7-9]|XII|XI|X|IX|VIII|VII)\s*', caseSensitive: false), '')
        .trim();
    final detailCtrl = TextEditingController(text: existingDetail);
    final formKey = GlobalKey<FormState>();

    final savedClass = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Ganti Kelas',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Jenjang: ${SchoolLevel.label(schoolLevel)}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: selectedGrade,
                  isExpanded: true,
                  decoration: AppTheme.inputDecoration(
                    label: 'Pilih Kelas',
                    icon: Icons.class_outlined,
                  ),
                  items: grades
                      .map(
                        (g) => DropdownMenuItem<int>(
                          value: g,
                          child: Text(
                            'Kelas $g',
                            style: const TextStyle(color: AppTheme.textPrimary),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDialogState(() => selectedGrade = v),
                  validator: (v) => v == null ? 'Pilih kelas' : null,
                ),
                if (schoolLevel == SchoolLevel.sma) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: detailCtrl,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    validator: (v) {
                      if (v == null || v.trim().length < 2) {
                        return 'Isi keterangan kelas (cth: RPL 1)';
                      }
                      return null;
                    },
                    decoration: AppTheme.inputDecoration(
                      label: 'Keterangan Kelas (cth: RPL 1)',
                      icon: Icons.badge_outlined,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                if (selectedGrade == null) return;
                final detail = detailCtrl.text.trim();
                final result = schoolLevel == SchoolLevel.sma && detail.isNotEmpty
                    ? '$selectedGrade $detail'
                    : '$selectedGrade';
                Navigator.of(ctx).pop(result);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    detailCtrl.dispose();
    if (savedClass == null || !mounted) return;
    try {
      await _firestoreService.updateStudentClass(user.uid, savedClass);
      if (!mounted) return;
      AppTheme.showSnackbar(context, 'Kelas diperbarui menjadi $savedClass.');
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal memperbarui kelas: $e',
        isError: true,
      );
    }
  }

  Future<void> _showChangeSchoolDialog() async {
    final user = _currentUser;
    if (user == null) return;
    String? chosen = user.schoolName.isEmpty ? null : user.schoolName;
    String? dialogError;

    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Ganti Nama Sekolah',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _firestoreService.streamSchools(),
            builder: (context, snapshot) {
              final schools = (snapshot.data ?? [])
                  .map((s) => s['name'] as String? ?? '')
                  .where((n) => n.isNotEmpty)
                  .toList();
              if (chosen != null && !schools.contains(chosen)) {
                chosen = null;
              }
              return DropdownButtonFormField<String>(
                initialValue: chosen,
                isExpanded: true,
                decoration: AppTheme.inputDecoration(
                  label: schools.isEmpty
                      ? 'Belum ada daftar sekolah'
                      : 'Pilih Sekolah Baru',
                  icon: Icons.apartment_rounded,
                ).copyWith(errorText: dialogError),
                items: schools
                    .map(
                      (name) => DropdownMenuItem(
                        value: name,
                        child: Text(name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: schools.isEmpty
                    ? null
                    : (val) => setDialogState(() {
                          chosen = val;
                          dialogError = null;
                        }),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal',
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                if (chosen == null || chosen!.isEmpty) {
                  setDialogState(
                    () => dialogError = 'Pilih sekolah terlebih dahulu.',
                  );
                  return;
                }
                if (chosen == user.schoolName) {
                  setDialogState(
                    () => dialogError = 'Pilih sekolah yang berbeda.',
                  );
                  return;
                }
                Navigator.of(ctx).pop(chosen);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == null || saved == user.schoolName) return;
    final isGuru = user.role == UserRole.guru;

    if (isGuru) {
      final verified = await _verifyGuruSchoolChangeOtp(user, saved);
      if (!verified || !mounted) return;
    }

    try {
      await _firestoreService.updateUserSchool(
        user.uid,
        saved,
        isGuru: isGuru,
      );
      if (!mounted) return;
      setState(() {
        _currentUser = user.copyWith(
          schoolName: saved,
          isVerifiedByTeacher: isGuru ? true : false,
          verificationStatus: isGuru ? 'verified' : 'pending',
          verifiedByName: isGuru ? user.verifiedByName : '',
          verifiedByUid: isGuru ? user.verifiedByUid : '',
        );
      });
      if (isGuru) {
        await _sosAlertSub?.cancel();
        _sosAlertSub = null;
        _initialSessionsLoaded = false;
        _knownSessionIds.clear();
        _listenForIncomingSos(guruSchoolName: saved);
        await LocationService.startGuruMonitor(user.uid, schoolName: saved);
      }
      _showSnackbar('Sekolah diubah ke $saved');
    } catch (_) {
      _showSnackbar('Gagal mengubah nama sekolah.', isError: true);
    }
  }

  Future<bool> _verifyGuruSchoolChangeOtp(
    UserModel user,
    String newSchoolName,
  ) async {
    String currentOtp = EmailOtpService.generateOtp();
    DateTime expiresAt = DateTime.now().add(const Duration(minutes: 5));

    try {
      await EmailOtpService.sendSchoolChangeOtp(
        toEmail: user.email,
        guruName: user.name,
        newSchoolName: newSchoolName,
        otp: currentOtp,
      );
    } on EmailOtpNotConfiguredException {
      _showSnackbar(
        'Key EmailJS belum diisi di email_otp_service.dart.',
        isError: true,
      );
      return false;
    } catch (e) {
      _showSnackbar('Gagal mengirim OTP ke ${user.email}: $e', isError: true);
      return false;
    }

    if (!mounted) return false;
    final otpCtrl = TextEditingController();
    String? errorText;
    bool resending = false;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Verifikasi Email Guru',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kode OTP 6 digit telah dikirim ke ${user.email} untuk konfirmasi pindah ke "$newSchoolName".',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  letterSpacing: 4,
                  fontWeight: FontWeight.w700,
                ),
                decoration: AppTheme.inputDecoration(
                  label: 'Kode OTP (6 digit)',
                  icon: Icons.pin_outlined,
                ).copyWith(errorText: errorText, counterText: ''),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: resending
                      ? null
                      : () async {
                          setDialogState(() => resending = true);
                          try {
                            currentOtp = EmailOtpService.generateOtp();
                            expiresAt = DateTime.now()
                                .add(const Duration(minutes: 5));
                            await EmailOtpService.sendSchoolChangeOtp(
                              toEmail: user.email,
                              guruName: user.name,
                              newSchoolName: newSchoolName,
                              otp: currentOtp,
                            );
                            setDialogState(() => errorText = null);
                            _showSnackbar('Kode OTP baru dikirim ke ${user.email}.');
                          } catch (_) {
                            setDialogState(() {
                              errorText = 'Gagal mengirim ulang OTP.';
                            });
                          } finally {
                            setDialogState(() => resending = false);
                          }
                        },
                  child: Text(
                    resending ? 'Mengirim...' : 'Kirim Ulang OTP',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final input = otpCtrl.text.trim();
                if (DateTime.now().isAfter(expiresAt)) {
                  setDialogState(() {
                    errorText = 'OTP kadaluarsa. Klik Kirim Ulang OTP.';
                  });
                  return;
                }
                if (!RegExp(r'^\d{6}$').hasMatch(input)) {
                  setDialogState(() {
                    errorText = 'Masukkan 6 digit angka OTP.';
                  });
                  return;
                }
                if (input != currentOtp) {
                  setDialogState(() => errorText = 'Kode OTP tidak sesuai.');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Verifikasi'),
            ),
          ],
        ),
      ),
    );

    otpCtrl.dispose();
    return confirmed == true;
  }

  Widget _buildGreeting() {
    final name = _currentUser?.name ?? 'Siswa';
    final kelas = _currentUser?.studentClass ?? '';
    final school = _currentUser?.schoolName ?? '';
    final verified = _currentUser?.isVerifiedByTeacher ?? false;
    final vStatus = _currentUser?.verificationStatus ?? 'pending';
    final statusLabel = vStatus == 'rejected'
        ? 'Akun ditolak'
        : (verified ? 'Akun sudah terverifikasi' : 'Menunggu verifikasi');

    return ModernHeroBanner(
      icon: _isSosActive ? Icons.emergency_rounded : Icons.shield_rounded,
      colors: _isSosActive
          ? const [Color(0xFFB71C1C), AppTheme.sosRed, Color(0xFFEF5350)]
          : null,
      title: 'Halo, $name',
      subtitle: school.isEmpty ? 'Siswa SYLVA' : school,
      badge: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          statusLabel,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      bottom: kelas.isNotEmpty
          ? Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _heroStatChip(
                  icon: Icons.class_outlined,
                  label: 'Kelas $kelas',
                ),
                _heroStatChip(
                  icon: _isSosActive
                      ? Icons.sensors_rounded
                      : Icons.verified_user_outlined,
                  label: _isSosActive ? 'SOS Aktif' : 'Siaga Darurat',
                ),
              ],
            )
          : null,
    );
  }

  Future<void> _sendAdminPasswordReset() async {
    final email = _currentUser?.email.trim() ?? '';
    if (email.isEmpty) {
      AppTheme.showSnackbar(
        context,
        'Email akun tidak ditemukan.',
        isError: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Reset Password Admin',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Link verifikasi reset password akan dikirim ke email:\n$email\n\nLanjutkan?',
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kirim Link'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _authService.sendPasswordReset(email: email);
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Link reset password dikirim ke $email. Cek inbox atau folder spam.',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final msg = e.code == 'too-many-requests'
          ? 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.'
          : 'Gagal mengirim link reset password (${e.code}).';
      AppTheme.showSnackbar(context, msg, isError: true);
    } catch (_) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal mengirim link reset password.',
        isError: true,
      );
    }
  }

  Widget _buildSuperAdminAkunTab({bool isSuperAdmin = true}) {
    final user = _currentUser;
    if (user == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }

    final roleLabel = isSuperAdmin ? 'Super Admin' : 'Admin Sekolah';
    final initials = user.name.trim().isEmpty
        ? (isSuperAdmin ? 'SA' : 'AD')
        : user.name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        ModernHeroBanner(
          leading: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          title: user.name.isEmpty ? roleLabel : user.name,
          subtitle: user.email,
          badge: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$roleLabel · Aktif',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: AppTheme.cardDecoration(radius: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ModernSectionHeader(title: 'Informasi Akun'),
              const SizedBox(height: 14),
              _accountRow(
                  Icons.admin_panel_settings_outlined, 'Peran', roleLabel),
              _accountRow(Icons.email_outlined, 'Email', user.email),
              if (!isSuperAdmin)
                _accountRow(
                  Icons.apartment_rounded,
                  'Sekolah',
                  user.schoolName,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: AppTheme.cardDecoration(radius: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ModernSectionHeader(title: 'Keamanan & Lupa Password'),
              const SizedBox(height: 10),
              Text(
                'Ingin mengubah atau lupa password akun $roleLabel? Sistem akan mengirim link verifikasi reset password ke email terdaftar.',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _sendAdminPasswordReset,
                  icon: const Icon(Icons.lock_reset_rounded, size: 19),
                  label: const Text('Ganti Password'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAkunTab({required bool isGuru}) {
    final user = _currentUser;
    if (user == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }

    final initials = user.name.trim().isEmpty
        ? '?'
        : user.name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();
    final statusText = !user.isActive
        ? 'Akun dinonaktifkan Admin'
        : user.verificationStatus == 'rejected'
            ? 'Akun ditolak'
            : (user.isVerifiedByTeacher
                ? 'Akun sudah terverifikasi'
                : 'Menunggu verifikasi');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        ModernHeroBanner(
          leading: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          title: user.name,
          subtitle: user.email,
          badge: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${UserRole.label(user.role)} · $statusText',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: AppTheme.cardDecoration(radius: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ModernSectionHeader(title: 'Informasi Akun'),
              const SizedBox(height: 14),
              if (isGuru) ...[
                _accountRow(Icons.badge_outlined, 'Peran',
                    UserRole.label(user.role)),
                _accountRow(Icons.phone_android_rounded, 'No. Telepon',
                    user.phone),
                _accountRow(Icons.verified_outlined, 'Status Data', statusText),
              ] else ...[
                _accountRow(Icons.class_outlined, 'Kelas', user.studentClass),
                _accountRow(
                    Icons.phone_android_rounded, 'No. Siswa', user.phone),
                _accountRow(Icons.contact_phone_outlined, 'No. Wali 1',
                    user.parentPhone1),
                _accountRow(Icons.contact_phone_outlined, 'No. Wali 2',
                    user.parentPhone2),
                _accountRow(Icons.verified_outlined, 'Status Data', statusText),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: AppTheme.cardDecoration(radius: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ModernSectionHeader(title: 'Sekolah Terdaftar'),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.primarySoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.apartment_rounded,
                          color: AppTheme.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        user.schoolName.isEmpty
                            ? 'Belum memilih sekolah'
                            : user.schoolName,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: user.isActive ? _showChangeSchoolDialog : null,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: Text(
                    user.isActive
                        ? 'Ganti Sekolah'
                        : 'Akun Dinonaktifkan oleh Admin',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (!isGuru) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: user.isActive ? _showChangeClassDialog : null,
                    icon: const Icon(Icons.class_outlined, size: 18),
                    label: const Text('Ganti Kelas'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _accountRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppTheme.primary, size: 17),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value.isEmpty ? '-' : value,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: AppTheme.cardDecoration(
        radius: 16,
        color: _isSosActive
            ? AppTheme.sosRed.withValues(alpha: 0.1)
            : AppTheme.surface,
        borderColor: _isSosActive
            ? AppTheme.sosRed.withValues(alpha: 0.35)
            : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isSosActive ? AppTheme.sosRed : AppTheme.safeGreen,
            ),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              _isSosActive
                  ? 'SOS Aktif – Berbagi lokasi & rekam suara'
                  : 'Aman – Tekan 2x saat darurat',
              style: TextStyle(
                color: _isSosActive ? AppTheme.sosRed : AppTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
