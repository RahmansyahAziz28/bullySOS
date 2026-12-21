import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/guide_link_card.dart';
import '../widgets/reset_countdown_card.dart';

/// Modern Super Admin dashboard for managing schools (CRUD + Soft Delete).
class SuperAdminView extends StatefulWidget {
  const SuperAdminView({super.key});

  @override
  State<SuperAdminView> createState() => _SuperAdminViewState();
}

class _SuperAdminViewState extends State<SuperAdminView> {
  final _firestoreService = FirestoreService();
  final _searchCtrl = TextEditingController();

  String _searchQuery = '';
  String _statusFilter = 'all'; // all, active, inactive

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showSchoolFormSheet({
    String? schoolId,
    String currentName = '',
    String currentNpsn = '',
    String currentAddress = '',
    String currentLevel = SchoolLevel.sma,
  }) async {
    final isEdit = schoolId != null;
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: currentName);
    final npsnCtrl = TextEditingController(text: currentNpsn);
    final addrCtrl = TextEditingController(text: currentAddress);
    String selectedLevel = SchoolLevel.normalize(
      currentLevel,
      schoolName: currentName,
    );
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
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isEdit
                                ? Icons.edit_location_alt_outlined
                                : Icons.add_business_rounded,
                            color: AppTheme.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEdit ? 'Edit Data Sekolah' : 'Tambah Sekolah Baru',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Text(
                                'Lengkapi nama, NPSN 8 digit, dan lokasi sekolah',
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
                    TextFormField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: (v) => Validators.validateRequired(
                        v,
                        'Masukkan nama sekolah',
                        minLength: 3,
                      ),
                      decoration: AppTheme.inputDecoration(
                        label: 'Nama Sekolah',
                        icon: Icons.school_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedLevel,
                      isExpanded: true,
                      decoration: AppTheme.inputDecoration(
                        label: 'Jenjang Sekolah',
                        icon: Icons.layers_outlined,
                      ),
                      items: SchoolLevel.all
                          .map(
                            (lvl) => DropdownMenuItem(
                              value: lvl,
                              child: Text(
                                SchoolLevel.label(lvl),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: AppTheme.textPrimary),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setSheetState(() => selectedLevel = v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: npsnCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: Validators.validateNpsn,
                      decoration: AppTheme.inputDecoration(
                        label: 'NPSN (8 digit)',
                        icon: Icons.numbers_rounded,
                      ).copyWith(counterText: ''),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: addrCtrl,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      validator: (v) => Validators.validateRequired(
                        v,
                        'Masukkan lokasi sekolah',
                        minLength: 3,
                      ),
                      decoration: AppTheme.inputDecoration(
                        label: 'Lokasi Sekolah',
                        icon: Icons.location_on_outlined,
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                if (!(formKey.currentState?.validate() ?? false)) {
                                  return;
                                }
                                setSheetState(() => submitting = true);
                                try {
                                  if (isEdit) {
                                    await _firestoreService.updateSchool(
                                      schoolId: schoolId,
                                      oldName: currentName,
                                      newName: nameCtrl.text,
                                      newNpsn: npsnCtrl.text,
                                      newAddress: addrCtrl.text,
                                      newLevel: selectedLevel,
                                    );
                                  } else {
                                    await _firestoreService.addSchool(
                                      name: nameCtrl.text,
                                      npsn: npsnCtrl.text,
                                      address: addrCtrl.text,
                                      level: selectedLevel,
                                    );
                                  }
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    isEdit
                                        ? 'Data sekolah berhasil diperbarui.'
                                        : 'Sekolah berhasil ditambahkan.',
                                  );
                                } catch (e) {
                                  setSheetState(() => submitting = false);
                                  if (!mounted) return;
                                  AppTheme.showSnackbar(
                                    context,
                                    e is StateError
                                        ? e.message
                                        : 'Gagal menyimpan sekolah: $e',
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
                            : Icon(isEdit
                                ? Icons.check_rounded
                                : Icons.add_rounded),
                        label: Text(
                          isEdit ? 'Simpan Perubahan' : 'Tambah Sekolah',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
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
    npsnCtrl.dispose();
    addrCtrl.dispose();
  }

  Future<void> _confirmToggleActive(
    String schoolId,
    String schoolName,
    bool currentlyActive,
  ) async {
    final actionLabel = currentlyActive ? 'Nonaktifkan' : 'Aktifkan Kembali';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          '$actionLabel Sekolah?',
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          currentlyActive
              ? 'Sekolah "$schoolName" akan dinonaktifkan (soft delete).\n\nSiswa dan guru di sekolah ini tidak bisa mengirim atau menerima bantuan SOS, sedangkan data riwayat tetap aman dan tidak tercampur.'
              : 'Sekolah "$schoolName" akan diaktifkan kembali sehingga siswa dan guru dapat menggunakan fitur SOS seperti semula.',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  currentlyActive ? AppTheme.sosRed : AppTheme.safeGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await _firestoreService.setSchoolActive(
        schoolId,
        !currentlyActive,
        schoolName: schoolName,
      );
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        currentlyActive
            ? 'Sekolah "$schoolName" dinonaktifkan.'
            : 'Sekolah "$schoolName" diaktifkan kembali.',
      );
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal mengubah status sekolah: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _firestoreService.streamSchools(includeInactive: true),
      builder: (context, snapshot) {
        final allSchools = snapshot.data ?? [];
        final activeCount = allSchools
            .where((s) => (s['isActive'] as bool? ?? true) == true)
            .length;
        final inactiveCount = allSchools.length - activeCount;

        final q = _searchQuery.trim().toLowerCase();
        final filtered = allSchools.where((s) {
          final active = s['isActive'] as bool? ?? true;
          if (_statusFilter == 'active' && !active) return false;
          if (_statusFilter == 'inactive' && active) return false;
          if (q.isEmpty) return true;
          final name = (s['name'] as String? ?? '').toLowerCase();
          final npsn = (s['npsn'] as String? ?? '').toLowerCase();
          final addr = (s['address'] as String? ?? '').toLowerCase();
          return name.contains(q) || npsn.contains(q) || addr.contains(q);
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // Hero Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primary, AppTheme.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Manajemen Sekolah',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Kelola daftar sekolah & NPSN terdaftar',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _showSchoolFormSheet(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'Tambah',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.primary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroStatBox(
                          label: 'Total Sekolah',
                          value: '${allSchools.length}',
                          icon: Icons.apartment_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _HeroStatBox(
                          label: 'Aktif',
                          value: '$activeCount',
                          icon: Icons.check_circle_outline_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _HeroStatBox(
                          label: 'Nonaktif',
                          value: '$inactiveCount',
                          icon: Icons.pause_circle_outline_rounded,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const ResetCountdownCard(compact: true),
            const SizedBox(height: 12),
            const GuideLinkCard(),
            const SizedBox(height: 16),

            // Search & Filter Bar
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v),
              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14),
              decoration: AppTheme.inputDecoration(
                label: 'Cari nama sekolah, NPSN, atau lokasi...',
                icon: Icons.search_rounded,
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded,
                            size: 18, color: AppTheme.textSecondary),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _FilterChipBtn(
                  label: 'Semua (${allSchools.length})',
                  selected: _statusFilter == 'all',
                  onTap: () => setState(() => _statusFilter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: 'Aktif ($activeCount)',
                  selected: _statusFilter == 'active',
                  onTap: () => setState(() => _statusFilter = 'active'),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: 'Nonaktif ($inactiveCount)',
                  selected: _statusFilter == 'inactive',
                  onTap: () => setState(() => _statusFilter = 'inactive'),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              )
            else if (snapshot.hasError)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Gagal memuat data sekolah.',
                    style: TextStyle(color: AppTheme.sosRed),
                  ),
                ),
              )
            else if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.school_outlined,
                        size: 40, color: AppTheme.textSecondary),
                    const SizedBox(height: 10),
                    Text(
                      allSchools.isEmpty
                          ? 'Belum ada sekolah terdaftar.'
                          : 'Tidak ada sekolah yang cocok.',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...filtered.map((s) {
                final id = s['id'] as String? ?? '';
                final name = s['name'] as String? ?? '';
                final npsn = s['npsn'] as String? ?? '';
                final address = s['address'] as String? ?? '';
                final level = SchoolLevel.normalize(
                  s['level'] as String?,
                  schoolName: name,
                );
                final isActive = s['isActive'] as bool? ?? true;

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isActive
                          ? AppTheme.border
                          : AppTheme.sosRed.withValues(alpha: 0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppTheme.primarySoft
                                  : AppTheme.sosRed.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.school_rounded,
                              color:
                                  isActive ? AppTheme.primary : AppTheme.sosRed,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: TextStyle(
                                    color: isActive
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isActive
                                            ? AppTheme.safeGreen
                                                .withValues(alpha: 0.12)
                                            : AppTheme.sosRed
                                                .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        isActive ? 'Aktif' : 'Nonaktif',
                                        style: TextStyle(
                                          color: isActive
                                              ? AppTheme.safeGreen
                                              : AppTheme.sosRed,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: level == SchoolLevel.smp
                                            ? Colors.teal.withValues(alpha: 0.12)
                                            : Colors.indigo.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        SchoolLevel.shortLabel(level),
                                        style: TextStyle(
                                          color: level == SchoolLevel.smp
                                              ? Colors.teal.shade700
                                              : Colors.indigo.shade700,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (npsn.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primarySoft,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          'NPSN $npsn',
                                          style: const TextStyle(
                                            color: AppTheme.primary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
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
                      if (address.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined,
                                size: 15, color: AppTheme.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                address,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Divider(height: 1, color: AppTheme.border),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton.icon(
                              onPressed: () => _showSchoolFormSheet(
                                schoolId: id,
                                currentName: name,
                                currentNpsn: npsn,
                                currentAddress: address,
                                currentLevel: level,
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text(
                                'Edit',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.primary,
                              ),
                            ),
                          ),
                          Container(
                              width: 1, height: 20, color: AppTheme.border),
                          Expanded(
                            child: TextButton.icon(
                              onPressed: () =>
                                  _confirmToggleActive(id, name, isActive),
                              icon: Icon(
                                isActive
                                    ? Icons.block_rounded
                                    : Icons.restore_rounded,
                                size: 16,
                              ),
                              label: Text(
                                isActive ? 'Nonaktifkan' : 'Aktifkan',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: isActive
                                    ? AppTheme.sosRed
                                    : AppTheme.safeGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}

class _HeroStatBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _HeroStatBox({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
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
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
