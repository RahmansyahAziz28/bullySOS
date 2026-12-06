import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _authService = AuthService();

  // Login fields
  final _loginEmailCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();
  final _loginFormKey = GlobalKey<FormState>();

  // Register (Siswa) fields
  final _registerNameCtrl = TextEditingController();
  final _registerEmailCtrl = TextEditingController();
  final _registerClassCtrl = TextEditingController();
  final _registerPhoneCtrl = TextEditingController();
  final _registerParent1Ctrl = TextEditingController();
  final _registerParent2Ctrl = TextEditingController();
  final _registerPasswordCtrl = TextEditingController();
  final _registerFormKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _loginPasswordVisible = false;
  bool _registerPasswordVisible = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginEmailCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _registerNameCtrl.dispose();
    _registerEmailCtrl.dispose();
    _registerClassCtrl.dispose();
    _registerPhoneCtrl.dispose();
    _registerParent1Ctrl.dispose();
    _registerParent2Ctrl.dispose();
    _registerPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!(_loginFormKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);

    try {
      await _authService.login(
        email: _loginEmailCtrl.text,
        password: _loginPasswordCtrl.text,
      );
      if (!mounted) return;
      _navigateToHome();
    } on FirebaseAuthException catch (e) {
      _showMessage(_mapAuthError(e.code), isError: true);
    } catch (_) {
      _showMessage('Terjadi kesalahan. Silakan coba lagi.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _register() async {
    if (!(_registerFormKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);

    try {
      await _authService.register(
        name: _registerNameCtrl.text,
        email: _registerEmailCtrl.text,
        password: _registerPasswordCtrl.text,
        phone: _registerPhoneCtrl.text,
        parentPhone1: _registerParent1Ctrl.text,
        parentPhone2: _registerParent2Ctrl.text,
        studentClass: _registerClassCtrl.text,
      );
      if (!mounted) return;
      _navigateToHome();
    } on FirebaseAuthException catch (e) {
      _showMessage(_mapAuthError(e.code), isError: true);
    } catch (_) {
      _showMessage('Terjadi kesalahan. Silakan coba lagi.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final emailCtrl = TextEditingController(text: _loginEmailCtrl.text);
    final phoneCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Lupa Password',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Masukkan email terdaftar dan konfirmasi nomor telepon siswa untuk mengirim link reset password.',
                style: TextStyle(
                  color: Colors.black.withValues(alpha: 0.65),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: emailCtrl,
                label: 'Email',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
              ),
              const SizedBox(height: 12),
              _buildTextField(
                controller: phoneCtrl,
                label: 'No. Telepon Siswa (opsional)',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal', style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
            child: const Text('Kirim Link'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      emailCtrl.dispose();
      phoneCtrl.dispose();
      return;
    }

    setState(() => _isLoading = true);
    try {
      await _authService.sendPasswordReset(
        email: emailCtrl.text,
        phone: phoneCtrl.text,
      );
      _showMessage(
        'Link reset password dikirim ke ${emailCtrl.text.trim()}.',
      );
    } on FirebaseAuthException catch (e) {
      _showMessage(_mapAuthError(e.code), isError: true);
    } catch (_) {
      _showMessage('Gagal mengirim link reset password.', isError: true);
    } finally {
      emailCtrl.dispose();
      phoneCtrl.dispose();
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _navigateToHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String _mapAuthError(String code) {
    switch (code) {
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'user-not-found':
        return 'Akun dengan email ini tidak ditemukan.';
      case 'wrong-password':
        return 'Password salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar.';
      case 'weak-password':
        return 'Password minimal 6 karakter.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'phone-mismatch':
        return 'Nomor telepon tidak sesuai dengan akun ini.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      default:
        return 'Autentikasi gagal. Silakan coba lagi.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              _buildHeader(),
              const SizedBox(height: 32),
              _buildTabBar(),
              const SizedBox(height: 24),
              if (_tabController.index == 0)
                _buildLoginForm()
              else
                _buildRegisterForm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.15),
            ),
          ),
          child: const Icon(
            Icons.shield_rounded,
            color: Colors.black,
            size: 30,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'SafeAlert',
          style: TextStyle(
            color: Colors.black,
            fontSize: 32,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Sistem SOS Sekolah',
          style: TextStyle(
            color: Colors.black.withValues(alpha: 0.55),
            fontSize: 15,
          ),
        ),
      ],
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.all(4),
        labelColor: Colors.white,
        unselectedLabelColor: Colors.black54,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        tabs: const [
          Tab(text: 'Login'),
          Tab(text: 'Daftar Siswa'),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        children: [
          _buildTextField(
            controller: _loginEmailCtrl,
            label: 'Email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: _validateEmail,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _loginPasswordCtrl,
            label: 'Password',
            icon: Icons.lock_outline_rounded,
            obscureText: !_loginPasswordVisible,
            suffixIcon: IconButton(
              icon: Icon(
                _loginPasswordVisible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.black45,
                size: 20,
              ),
              onPressed: () => setState(
                () => _loginPasswordVisible = !_loginPasswordVisible,
              ),
            ),
            validator: _validatePassword,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _isLoading ? null : _showForgotPasswordDialog,
              child: const Text(
                'Lupa Password?',
                style: TextStyle(color: Colors.black87, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildPrimaryButton(
            label: 'Login',
            onPressed: _isLoading ? null : _login,
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        children: [
          _buildTextField(
            controller: _registerNameCtrl,
            label: 'Nama Siswa',
            icon: Icons.person_outline_rounded,
            validator: (v) => _validateRequired(v, 'Masukkan nama siswa'),
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _registerEmailCtrl,
            label: 'Email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: _validateEmail,
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _registerClassCtrl,
            label: 'Kelas (cth: X IPA 1)',
            icon: Icons.class_outlined,
            validator: (v) => _validateRequired(v, 'Masukkan kelas'),
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _registerPhoneCtrl,
            label: 'No. Telepon Siswa',
            icon: Icons.phone_android_rounded,
            keyboardType: TextInputType.phone,
            validator: (v) => _validatePhone(v, 'Masukkan nomor telepon siswa'),
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _registerParent1Ctrl,
            label: 'No. Telepon Orang Tua / Wali 1',
            icon: Icons.contact_phone_outlined,
            keyboardType: TextInputType.phone,
            validator: (v) => _validatePhone(v, 'Masukkan nomor orang tua 1'),
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _registerParent2Ctrl,
            label: 'No. Telepon Orang Tua / Wali 2',
            icon: Icons.contact_phone_outlined,
            keyboardType: TextInputType.phone,
            validator: (v) => _validatePhone(v, 'Masukkan nomor orang tua 2'),
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _registerPasswordCtrl,
            label: 'Password',
            icon: Icons.lock_outline_rounded,
            obscureText: !_registerPasswordVisible,
            suffixIcon: IconButton(
              icon: Icon(
                _registerPasswordVisible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.black45,
                size: 20,
              ),
              onPressed: () => setState(
                () => _registerPasswordVisible = !_registerPasswordVisible,
              ),
            ),
            validator: _validatePassword,
          ),
          const SizedBox(height: 24),
          _buildPrimaryButton(
            label: 'Daftar Akun Siswa',
            onPressed: _isLoading ? null : _register,
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: const TextStyle(color: Colors.black),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.black.withValues(alpha: 0.55)),
        prefixIcon: Icon(icon, color: Colors.black45, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.04),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.15)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.black, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD32F2F)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD32F2F)),
        ),
        errorStyle: const TextStyle(color: Color(0xFFD32F2F)),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          disabledBackgroundColor: Colors.black.withValues(alpha: 0.4),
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
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  letterSpacing: 0.5,
                ),
              ),
      ),
    );
  }

  String? _validateRequired(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  String? _validatePhone(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) return 'Nomor telepon minimal 8 digit';
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return 'Masukkan email';
    final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
    if (!emailRegex.hasMatch(value.trim())) return 'Format email tidak valid';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Masukkan password';
    if (value.length < 6) return 'Password minimal 6 karakter';
    return null;
  }
}
