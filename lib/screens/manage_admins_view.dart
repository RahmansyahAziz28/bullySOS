import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/modern_ui.dart';

/// Modern Super Admin panel for full Admin CRUD (Create, Edit Name/School, Soft Delete).
/// Enforces max 1 active Admin per school.
class ManageAdminsView extends StatefulWidget {
  final UserModel? superAdmin;

  const ManageAdminsView({super.key, this.superAdmin});

  @override
  State<ManageAdminsView> createState() => _ManageAdminsViewState();
}

class _ManageAdminsViewState extends State<ManageAdminsView> {
  final _firestoreService = FirestoreService();
  final _authService = AuthService();
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'all'; // all, active, inactive

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddAdminSheet(List<String> availableSchools) async {
    if (availableSchools.isEmpty) {
      AppTheme.showSnackbar(
        context,
        'Semua sekolah aktif sudah memiliki Admin aktif (maks. 1 Admin per sekolah).',
        isError: true,
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String? selectedSchool = availableSchools.first;
    bool passwordVisible = false;
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.admin_panel_settings_rounded,
                            color: AppTheme.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tambah Admin Sekolah',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Maksimal 1 Admin aktif per sekolah · gunakan email asli',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: selectedSchool,
                      isExpanded: true,
                      decoration: AppTheme.inputDecoration(
                        label: 'Pilih Sekolah',
                        icon: Icons.apartment_rounded,
                      ),
                      items: availableSchools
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
                      onChanged: (val) =>
                          setSheetState(() => selectedSchool = val),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Pilih sekolah' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: (v) =>
                          Validators.validateName(v, label: 'nama admin'),
                      decoration: AppTheme.inputDecoration(
                        label: 'Nama Admin',
                        icon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: Validators.validateEmail,
                      decoration: AppTheme.inputDecoration(
                        label: 'Email Asli Admin',
                        icon: Icons.email_outlined,
                      ).copyWith(
                        helperText:
                            'Gunakan email aktif agar bisa lupa/ganti password.',
                        helperStyle: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: passwordCtrl,
                      obscureText: !passwordVisible,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: Validators.validatePassword,
                      decoration: AppTheme.inputDecoration(
                        label: 'Password Awal',
                        icon: Icons.lock_outline_rounded,
                        suffixIcon: IconButton(
                          icon: Icon(
                            passwordVisible
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: AppTheme.textSecondary,
                            size: 20,
                          ),
                          onPressed: () => setSheetState(
                            () => passwordVisible = !passwordVisible,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                if (!(formKey.currentState?.validate() ??
                                    false)) {
                                  return;
                                }
                                setSheetState(() => submitting = true);
                                try {
                                  await _authService.createManagedUser(
                                    name: nameCtrl.text,
                                    email: emailCtrl.text,
                                    password: passwordCtrl.text,
                                    role: UserRole.admin,
                                    schoolName: selectedSchool ?? '',
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    'Admin untuk $selectedSchool berhasil dibuat.',
                                  );
                                } on FirebaseAuthException catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  final msg = switch (e.code) {
                                    'email-already-in-use' =>
                                      'Email ini sudah digunakan akun lain.',
                                    'invalid-email' =>
                                      'Format email tidak valid.',
                                    'weak-password' =>
                                      'Password minimal 6 karakter.',
                                    _ => 'Gagal membuat admin (${e.code}).',
                                  };
                                  AppTheme.showSnackbar(
                                    context,
                                    msg,
                                    isError: true,
                                  );
                                } on StateError catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    e.message,
                                    isError: true,
                                  );
                                } catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    'Gagal membuat admin: $e',
                                    isError: true,
                                  );
                                }
                              },
                        icon: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.person_add_alt_1_rounded,
                                size: 19),
                        label: const Text('Simpan Admin'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    nameCtrl.dispose();
    emailCtrl.dispose();
    passwordCtrl.dispose();
  }

  Future<void> _showEditAdminSheet(
    UserModel admin,
    List<String> activeSchools,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: admin.name);
    final schoolOptions = <String>{
      ...activeSchools,
      if (admin.schoolName.isNotEmpty) admin.schoolName,
    }.toList();
    String? selectedSchool =
        admin.schoolName.isEmpty ? null : admin.schoolName;
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Edit Data Admin',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      admin.email,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: (v) =>
                          Validators.validateName(v, label: 'nama admin'),
                      decoration: AppTheme.inputDecoration(
                        label: 'Nama Admin',
                        icon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedSchool,
                      isExpanded: true,
                      decoration: AppTheme.inputDecoration(
                        label: 'Sekolah',
                        icon: Icons.apartment_rounded,
                      ),
                      items: schoolOptions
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
                      onChanged: (val) =>
                          setSheetState(() => selectedSchool = val),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Pilih sekolah' : null,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                if (!(formKey.currentState?.validate() ??
                                    false)) {
                                  return;
                                }
                                setSheetState(() => submitting = true);
                                try {
                                  await _firestoreService.updateAdmin(
                                    admin: admin,
                                    newName: nameCtrl.text,
                                    newSchool: selectedSchool ?? '',
                                    actor: widget.superAdmin,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    'Data admin berhasil diperbarui.',
                                  );
                                } on StateError catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    e.message,
                                    isError: true,
                                  );
                                } catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    'Gagal memperbarui admin: $e',
                                    isError: true,
                                  );
                                }
                              },
                        icon: submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 19),
                        label: const Text('Simpan Perubahan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    nameCtrl.dispose();
  }

  Future<void> _confirmToggleAdmin(UserModel admin) async {
    final willActivate = !admin.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          willActivate ? 'Aktifkan Admin?' : 'Nonaktifkan Admin?',
          style: TextStyle(
            color: willActivate ? AppTheme.safeGreen : AppTheme.sosRed,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          willActivate
              ? 'Aktifkan kembali akun Admin "${admin.name}" untuk ${admin.schoolName}?'
              : 'Nonaktifkan akun Admin "${admin.name}" (${admin.schoolName})?\n\nAkun tidak dihapus permanen (soft delete) dan sekolah ini dapat diisi Admin baru.',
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
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  willActivate ? AppTheme.safeGreen : AppTheme.sosRed,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: Text(willActivate ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await _firestoreService.setAdminActive(
        admin: admin,
        isActive: willActivate,
        actor: widget.superAdmin,
      );
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        willActivate
            ? 'Admin ${admin.name} berhasil diaktifkan kembali.'
            : 'Admin ${admin.name} berhasil dinonaktifkan.',
        isError: !willActivate,
      );
    } on StateError catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(context, e.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal memperbarui status admin: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _firestoreService.streamSchools(),
      builder: (context, schoolSnap) {
        final activeSchools = (schoolSnap.data ?? [])
            .map((s) => (s['name'] as String? ?? '').trim())
            .where((n) => n.isNotEmpty)
            .toList();

        return StreamBuilder<List<UserModel>>(
          stream: _firestoreService.streamUsersByRole(UserRole.admin),
          builder: (context, adminSnap) {
            final admins = adminSnap.data ?? [];
            final activeAdmins = admins.where((a) => a.isActive).toList();
            final inactiveCount = admins.length - activeAdmins.length;
            final schoolsWithActiveAdmin = activeAdmins
                .map((a) => a.schoolName.trim().toLowerCase())
                .where((s) => s.isNotEmpty)
                .toSet();
            final availableSchools = activeSchools
                .where((s) => !schoolsWithActiveAdmin.contains(s.toLowerCase()))
                .toList();

            final q = _searchQuery.trim().toLowerCase();
            final filteredAdmins = admins.where((a) {
              if (_statusFilter == 'active' && !a.isActive) return false;
              if (_statusFilter == 'inactive' && a.isActive) return false;
              if (q.isEmpty) return true;
              return a.name.toLowerCase().contains(q) ||
                  a.email.toLowerCase().contains(q) ||
                  a.schoolName.toLowerCase().contains(q);
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                ModernHeroBanner(
                  icon: Icons.admin_panel_settings_rounded,
                  title: 'Admin Sekolah',
                  subtitle:
                      'Setiap sekolah memiliki 1 Admin aktif untuk mengelola guru & siswa.',
                  bottom: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _statPill(
                            Icons.people_outline_rounded,
                            '${activeAdmins.length} Aktif',
                          ),
                          _statPill(
                            Icons.block_rounded,
                            '$inactiveCount Nonaktif',
                          ),
                          _statPill(
                            Icons.apartment_rounded,
                            '${availableSchools.length} Sekolah Kosong',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              _showAddAdminSheet(availableSchools),
                          icon: const Icon(Icons.person_add_alt_1_rounded,
                              size: 18),
                          label: Text(
                            availableSchools.isEmpty
                                ? 'Semua Sekolah Sudah Memiliki Admin'
                                : 'Tambah Admin Sekolah',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppTheme.primaryDark,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Cari nama admin, email, atau sekolah...',
                    hintStyle: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13.5,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.textSecondary,
                              size: 18,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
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
                      borderSide: const BorderSide(
                          color: AppTheme.primary, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _filterChip('Semua (${admins.length})', 'all'),
                    const SizedBox(width: 8),
                    _filterChip('Aktif (${activeAdmins.length})', 'active'),
                    const SizedBox(width: 8),
                    _filterChip('Nonaktif ($inactiveCount)', 'inactive'),
                  ],
                ),
                const SizedBox(height: 16),
                ModernSectionHeader(
                  title: 'Daftar Admin Sekolah',
                  trailing: Text(
                    '${filteredAdmins.length} akun',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (adminSnap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    ),
                  )
                else if (admins.isEmpty)
                  const ModernEmptyState(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Belum Ada Admin Sekolah',
                    subtitle:
                        'Tambahkan 1 Admin per sekolah agar Admin dapat mengelola guru & siswa di sekolahnya.',
                  )
                else if (filteredAdmins.isEmpty)
                  ModernEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Admin Tidak Ditemukan',
                    subtitle:
                        'Tidak ada admin yang cocok dengan filter atau pencarian.',
                  )
                else
                  ...filteredAdmins
                      .map((a) => _buildAdminCard(a, activeSchools)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = _statusFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _statPill(IconData icon, String label) {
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

  Widget _buildAdminCard(UserModel admin, List<String> activeSchools) {
    final active = admin.isActive;
    final initials = admin.name.trim().isEmpty
        ? 'AD'
        : admin.name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();
    final dateStr =
        DateFormat('dd MMM yyyy').format(admin.createdAt.toLocal());

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(
        radius: 18,
        borderColor: active ? null : AppTheme.sosRed.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: active ? AppTheme.heroGradient : null,
                  color: active ? null : AppTheme.sosRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: TextStyle(
                    color: active ? Colors.white : AppTheme.sosRed,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            admin.name,
                            style: TextStyle(
                              color: active
                                  ? AppTheme.textPrimary
                                  : AppTheme.textSecondary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppTheme.safeGreen.withValues(alpha: 0.12)
                                : AppTheme.sosRed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            active ? 'Aktif' : 'Nonaktif',
                            style: TextStyle(
                              color:
                                  active ? AppTheme.safeGreen : AppTheme.sosRed,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      admin.email,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.apartment_rounded,
                                color: AppTheme.primary,
                                size: 13,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                admin.schoolName.isEmpty
                                    ? '-'
                                    : admin.schoolName,
                                style: const TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceMuted,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Text(
                            'Dibuat $dateStr',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _showEditAdminSheet(admin, activeSchools),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text(
                    'Edit',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
                ),
              ),
              Container(width: 1, height: 22, color: AppTheme.border),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _confirmToggleAdmin(admin),
                  icon: Icon(
                    active
                        ? Icons.person_off_outlined
                        : Icons.person_add_outlined,
                    size: 16,
                  ),
                  label: Text(
                    active ? 'Nonaktifkan' : 'Aktifkan',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        active ? AppTheme.sosRed : AppTheme.safeGreen,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
