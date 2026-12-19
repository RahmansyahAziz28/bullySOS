import 'package:material_ui/material_ui.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/guide_link_card.dart';

/// Super Admin view: only adds & lists schools.
class SuperAdminView extends StatefulWidget {
  const SuperAdminView({super.key});

  @override
  State<SuperAdminView> createState() => _SuperAdminViewState();
}

class _SuperAdminViewState extends State<SuperAdminView> {
  final _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _npsnCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _npsnCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _addSchool() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);

    try {
      await _firestoreService.addSchool(
        name: _nameCtrl.text,
        npsn: _npsnCtrl.text,
        address: _addressCtrl.text,
      );
      _nameCtrl.clear();
      _npsnCtrl.clear();
      _addressCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sekolah berhasil ditambahkan.'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError ? e.message : 'Gagal menambahkan sekolah: $e',
          ),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showEditDialog(
    String schoolId,
    String currentName,
    String currentNpsn,
    String currentAddress,
  ) async {
    final nameCtrl = TextEditingController(text: currentName);
    final npsnCtrl = TextEditingController(text: currentNpsn);
    final addrCtrl = TextEditingController(text: currentAddress);
    final editKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Edit Sekolah',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Form(
          key: editKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              if (editKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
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
    );

    if (saved == true && mounted) {
      try {
        await _firestoreService.updateSchool(
          schoolId: schoolId,
          oldName: currentName,
          newName: nameCtrl.text,
          newNpsn: npsnCtrl.text,
          newAddress: addrCtrl.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data sekolah diperbarui.'),
            backgroundColor: AppTheme.safeGreen,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError ? e.message : 'Gagal memperbarui sekolah: $e',
            ),
            backgroundColor: AppTheme.sosRed,
          ),
        );
      }
    }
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
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await _firestoreService.setSchoolActive(schoolId, !currentlyActive);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            currentlyActive
                ? 'Sekolah "$schoolName" dinonaktifkan.'
                : 'Sekolah "$schoolName" diaktifkan kembali.',
          ),
          backgroundColor: AppTheme.safeGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengubah status sekolah: $e'),
          backgroundColor: AppTheme.sosRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const GuideLinkCard(),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.border),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tambah Sekolah',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameCtrl,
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
                TextFormField(
                  controller: _npsnCtrl,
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
                  controller: _addressCtrl,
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
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _addSchool,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.add_business_rounded),
                    label: const Text(
                      'Tambah Sekolah',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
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
        const SizedBox(height: 24),
        const Text(
          'Daftar Sekolah Terdaftar',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _firestoreService.streamSchools(includeInactive: true),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              );
            }
            if (snapshot.hasError) {
              return const Text(
                'Gagal memuat data sekolah.',
                style: TextStyle(color: AppTheme.sosRed),
              );
            }
            final schools = snapshot.data ?? [];
            if (schools.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: const Text(
                  'Belum ada sekolah terdaftar.',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              );
            }
            return Column(
              children: schools.map((s) {
                final id = s['id'] as String? ?? '';
                final name = s['name'] as String? ?? '';
                final npsn = s['npsn'] as String? ?? '';
                final address = s['address'] as String? ?? '';
                final isActive = s['isActive'] as bool? ?? true;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isActive
                          ? AppTheme.border
                          : AppTheme.sosRed.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: isActive
                            ? AppTheme.primarySoft
                            : AppTheme.sosRed.withValues(alpha: 0.1),
                        child: Icon(
                          Icons.school_rounded,
                          color: isActive ? AppTheme.primary : AppTheme.sosRed,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isActive
                                          ? AppTheme.textPrimary
                                          : AppTheme.textSecondary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? AppTheme.safeGreen
                                            .withValues(alpha: 0.12)
                                        : AppTheme.sosRed
                                            .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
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
                              ],
                            ),
                            if (npsn.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'NPSN: $npsn',
                                style: const TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (address.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                address,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit Sekolah',
                        icon: const Icon(Icons.edit_outlined,
                            color: AppTheme.primary, size: 20),
                        onPressed: () =>
                            _showEditDialog(id, name, npsn, address),
                      ),
                      IconButton(
                        tooltip: isActive
                            ? 'Nonaktifkan Sekolah'
                            : 'Aktifkan Kembali',
                        icon: Icon(
                          isActive
                              ? Icons.delete_outline_rounded
                              : Icons.restore_rounded,
                          color:
                              isActive ? AppTheme.sosRed : AppTheme.safeGreen,
                          size: 20,
                        ),
                        onPressed: () =>
                            _confirmToggleActive(id, name, isActive),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
