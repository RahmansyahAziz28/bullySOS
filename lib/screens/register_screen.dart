import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../utils/validators.dart';
import 'home_screen.dart';
import 'verify_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();

  String? _selectedSchool;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _classCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _parent1Ctrl = TextEditingController();
  final _parent2Ctrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isLoading = false;
  bool _passwordVisible = false;

  bool get _isGuru => Validators.isTeacherBelajarEmail(_emailCtrl.text);

  @override
  void initState() {
    super.initState();
    _emailCtrl.addListener(_onEmailChanged);
  }

  void _onEmailChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _emailCtrl.removeListener(_onEmailChanged);
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _classCtrl.dispose();
    _phoneCtrl.dispose();
    _parent1Ctrl.dispose();
    _parent2Ctrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedSchool == null || _selectedSchool!.isEmpty) {
      _showError('Pilih sekolah terlebih dahulu.');
      return;
    }
    setState(() => _isLoading = true);

    try {
      final isGuru = _isGuru;

      await _authService.register(
        name: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        schoolName: _selectedSchool!,
        phone: _phoneCtrl.text,
        parentPhone1: isGuru ? '' : _parent1Ctrl.text,
        parentPhone2: isGuru ? '' : _parent2Ctrl.text,
        studentClass: isGuru ? '' : _classCtrl.text,
      );
      if (!mounted) return;
      final current = _authService.currentUser;
      final isTestEmail = current?.email?.endsWith('.test') ?? false;
      if (!isGuru &&
          current != null &&
          !current.emailVerified &&
          !isTestEmail) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const VerifyEmailScreen()),
          (_) => false,
        );
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      _showError(_mapAuthError(e.code));
    } catch (_) {
      _showError('Terjadi kesalahan. Silakan coba lagi.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.sosRed,
      ),
    );
  }

  String _mapAuthError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar.';
      case 'weak-password':
        return 'Password minimal 6 karakter.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      default:
        return 'Pendaftaran gagal. Silakan coba lagi.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGuru = _isGuru;
    final isSiswa = !isGuru;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppTheme.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Daftar Akun',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 32),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Gunakan email @guru.*.belajar.id untuk mendaftar sebagai Guru.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  validator: Validators.validateEmail,
                  decoration: AppTheme.inputDecoration(
                    label: 'Email',
                    icon: Icons.email_outlined,
                  ),
                ),
                const SizedBox(height: 14),
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _firestoreService.streamSchools(),
                  builder: (context, snapshot) {
                    final schools = (snapshot.data ?? [])
                        .map((s) => s['name'] as String? ?? '')
                        .where((n) => n.isNotEmpty)
                        .toList();

                    if (_selectedSchool != null &&
                        !schools.contains(_selectedSchool)) {
                      _selectedSchool = null;
                    }

                    return DropdownButtonFormField<String>(
                      initialValue: _selectedSchool,
                      isExpanded: true,
                      decoration: AppTheme.inputDecoration(
                        label: schools.isEmpty
                            ? 'Belum ada sekolah (hubungi Super Admin)'
                            : 'Pilih Sekolah',
                        icon: Icons.apartment_rounded,
                      ),
                      items: schools
                          .map(
                            (name) => DropdownMenuItem(
                              value: name,
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: AppTheme.textPrimary),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: schools.isEmpty
                          ? null
                          : (val) => setState(() => _selectedSchool = val),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Pilih sekolah' : null,
                    );
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  validator: (v) => Validators.validateName(
                    v,
                    label: isSiswa ? 'nama siswa' : 'nama guru',
                  ),
                  decoration: AppTheme.inputDecoration(
                    label: isSiswa ? 'Nama Siswa' : 'Nama Guru',
                    icon: Icons.person_outline_rounded,
                  ),
                ),
                if (isSiswa) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _classCtrl,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    validator: (v) => Validators.validateRequired(
                      v,
                      'Masukkan kelas',
                      minLength: 2,
                    ),
                    decoration: AppTheme.inputDecoration(
                      label: 'Kelas (cth: X IPA 1)',
                      icon: Icons.class_outlined,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  validator: (v) => Validators.validatePhone(
                    v,
                    emptyMessage: isSiswa
                        ? 'Masukkan nomor telepon siswa'
                        : 'Masukkan nomor telepon guru',
                  ),
                  decoration: AppTheme.inputDecoration(
                    label: isSiswa
                        ? 'No. Telepon Siswa'
                        : 'No. Telepon Guru',
                    icon: Icons.phone_android_rounded,
                  ),
                ),
                if (isSiswa) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _parent1Ctrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    validator: (v) => Validators.validatePhone(
                      v,
                      emptyMessage: 'Masukkan nomor orang tua 1',
                    ),
                    decoration: AppTheme.inputDecoration(
                      label: 'No. Telepon Orang Tua / Wali 1',
                      icon: Icons.contact_phone_outlined,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _parent2Ctrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    validator: (v) {
                      final base = Validators.validatePhone(
                        v,
                        emptyMessage: 'Masukkan nomor orang tua 2',
                      );
                      if (base != null) return base;
                      if (Validators.normalizePhone(_parent1Ctrl.text) ==
                          Validators.normalizePhone(v ?? '')) {
                        return 'No. Wali 2 tidak boleh sama dengan No. Wali 1';
                      }
                      return null;
                    },
                    decoration: AppTheme.inputDecoration(
                      label: 'No. Telepon Orang Tua / Wali 2',
                      icon: Icons.contact_phone_outlined,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: !_passwordVisible,
                  style: const TextStyle(color: AppTheme.textPrimary),
                  validator: Validators.validatePassword,
                  decoration: AppTheme.inputDecoration(
                    label: 'Password',
                    icon: Icons.lock_outline_rounded,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _passwordVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: AppTheme.textSecondary,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      disabledBackgroundColor:
                          AppTheme.primary.withValues(alpha: 0.45),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Daftar',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              letterSpacing: 0.5,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Sudah punya akun? ',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Login disini',
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
