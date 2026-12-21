import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../widgets/modern_ui.dart';

/// Admin Sekolah view for managing student accounts:
/// - Deactivate / reactivate individual student accounts
/// - Bulk-deactivate all graduating students (grade 9 for SMP, grade 12 for SMA)
class ManageStudentsView extends StatefulWidget {
  final UserModel admin;

  const ManageStudentsView({
    super.key,
    required this.admin,
  });

  @override
  State<ManageStudentsView> createState() => _ManageStudentsViewState();
}

class _ManageStudentsViewState extends State<ManageStudentsView> {
  final _firestoreService = FirestoreService();
  final _searchCtrl = TextEditingController();

  String _searchQuery = '';
  String _statusFilter = 'all'; // all, active, inactive
  int? _gradeFilter; // null = all grades
  bool _isBulkProcessing = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmToggleStudent(UserModel student) async {
    final willActivate = !student.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          willActivate ? 'Aktifkan Akun Siswa?' : 'Nonaktifkan Akun Siswa?',
          style: TextStyle(
            color: willActivate ? AppTheme.safeGreen : AppTheme.sosRed,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          willActivate
              ? 'Aktifkan kembali akun "${student.name}" (${student.studentClass.isEmpty ? '-' : student.studentClass})?'
              : 'Nonaktifkan akun "${student.name}" (${student.studentClass.isEmpty ? '-' : student.studentClass})?\n\nAkun yang dinonaktifkan akan terkunci dan tidak dapat mengaktifkan kembali secara mandiri.',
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
      await _firestoreService.setStudentActive(
        student: student,
        admin: widget.admin,
        isActive: willActivate,
      );
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        willActivate
            ? 'Akun ${student.name} berhasil diaktifkan kembali.'
            : 'Akun ${student.name} berhasil dinonaktifkan.',
        isError: !willActivate,
      );
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal memperbarui status siswa: $e',
        isError: true,
      );
    }
  }

  Future<void> _confirmBulkDeactivate({
    required int graduatingGrade,
    required int count,
  }) async {
    if (count == 0) {
      AppTheme.showSnackbar(
        context,
        'Tidak ada akun siswa aktif di kelas $graduatingGrade.',
        isError: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Nonaktifkan Semua Kelas $graduatingGrade?',
          style: const TextStyle(
            color: AppTheme.sosRed,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Sebanyak $count akun siswa aktif kelas $graduatingGrade di ${widget.admin.schoolName} akan dinonaktifkan sekaligus.\n\nSiswa tidak dapat mengaktifkan akunnya sendiri setelah dinonaktifkan.',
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
              backgroundColor: AppTheme.sosRed,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: Text('Nonaktifkan ($count)'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isBulkProcessing = true);
    try {
      final deactivated = await _firestoreService.deactivateGraduatingStudents(
        schoolName: widget.admin.schoolName,
        graduatingGrade: graduatingGrade,
        admin: widget.admin,
      );
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        '$deactivated akun siswa kelas $graduatingGrade berhasil dinonaktifkan.',
      );
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal menonaktifkan massal: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isBulkProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final schoolName = widget.admin.schoolName;

    return StreamBuilder<String>(
      stream: _firestoreService.streamSchoolLevel(schoolName),
      initialData: SchoolLevel.normalize(null, schoolName: schoolName),
      builder: (context, levelSnap) {
        final level = levelSnap.data ?? SchoolLevel.sma;
        final grades = SchoolLevel.gradesFor(level);
        final graduatingGrade = SchoolLevel.graduatingGradeFor(level);

        return StreamBuilder<List<UserModel>>(
          stream: _firestoreService.streamUsersByRole(
            UserRole.siswa,
            schoolName: schoolName,
          ),
          builder: (context, snap) {
            final students = snap.data ?? [];
            final activeCount = students.where((s) => s.isActive).length;
            final inactiveCount = students.length - activeCount;
            final graduatingActiveCount = students
                .where((s) => s.isActive && s.gradeNumber == graduatingGrade)
                .length;

            final q = _searchQuery.trim().toLowerCase();
            final filtered = students.where((s) {
              if (_statusFilter == 'active' && !s.isActive) return false;
              if (_statusFilter == 'inactive' && s.isActive) return false;
              if (_gradeFilter != null && s.gradeNumber != _gradeFilter) {
                return false;
              }
              if (q.isEmpty) return true;
              return s.name.toLowerCase().contains(q) ||
                  s.email.toLowerCase().contains(q) ||
                  s.studentClass.toLowerCase().contains(q);
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                ModernHeroBanner(
                  icon: Icons.groups_rounded,
                  title: 'Kelola Akun Siswa',
                  subtitle:
                      '$schoolName · ${SchoolLevel.shortLabel(level)} (Kelas ${grades.first}–${grades.last})',
                  bottom: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _statPill(Icons.check_circle_outline,
                              '$activeCount Aktif'),
                          _statPill(
                              Icons.block_rounded, '$inactiveCount Nonaktif'),
                          _statPill(
                            Icons.school_outlined,
                            'Kelas $graduatingGrade Aktif: $graduatingActiveCount',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isBulkProcessing
                              ? null
                              : () => _confirmBulkDeactivate(
                                    graduatingGrade: graduatingGrade,
                                    count: graduatingActiveCount,
                                  ),
                          icon: _isBulkProcessing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.sosRed,
                                  ),
                                )
                              : const Icon(Icons.person_off_rounded, size: 18),
                          label: Text(
                            'Nonaktifkan Semua Kelas $graduatingGrade ($graduatingActiveCount)',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppTheme.sosRed,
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
                    hintText: 'Cari nama siswa, email, atau kelas...',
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
                        color: AppTheme.primary,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _chip(
                        label: 'Semua (${students.length})',
                        selected: _statusFilter == 'all',
                        onTap: () => setState(() => _statusFilter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _chip(
                        label: 'Aktif ($activeCount)',
                        selected: _statusFilter == 'active',
                        onTap: () => setState(() => _statusFilter = 'active'),
                      ),
                      const SizedBox(width: 8),
                      _chip(
                        label: 'Nonaktif ($inactiveCount)',
                        selected: _statusFilter == 'inactive',
                        onTap: () => setState(() => _statusFilter = 'inactive'),
                      ),
                      const SizedBox(width: 12),
                      for (final g in grades) ...[
                        _chip(
                          label: 'Kelas $g',
                          selected: _gradeFilter == g,
                          onTap: () => setState(() =>
                              _gradeFilter = _gradeFilter == g ? null : g),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ModernSectionHeader(
                  title: 'Daftar Siswa',
                  trailing: Text(
                    '${filtered.length} siswa',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    ),
                  )
                else if (students.isEmpty)
                  const ModernEmptyState(
                    icon: Icons.groups_outlined,
                    title: 'Belum Ada Siswa Terdaftar',
                    subtitle:
                        'Siswa yang mendaftar ke sekolah ini akan muncul di sini.',
                  )
                else if (filtered.isEmpty)
                  const ModernEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Tidak Ada Siswa Cocok',
                    subtitle: 'Coba ubah filter status, kelas, atau kata kunci.',
                  )
                else
                  ...filtered.map(_buildStudentCard),
              ],
            );
          },
        );
      },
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

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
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

  Widget _buildStudentCard(UserModel student) {
    final active = student.isActive;
    final grade = student.gradeNumber;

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
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: active
                      ? AppTheme.primarySoft
                      : AppTheme.sosRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  active ? Icons.person_rounded : Icons.person_off_rounded,
                  color: active ? AppTheme.primary : AppTheme.sosRed,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      style: TextStyle(
                        color: active
                            ? AppTheme.textPrimary
                            : AppTheme.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      student.email,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: active
                      ? AppTheme.safeGreen.withValues(alpha: 0.12)
                      : AppTheme.sosRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  active ? 'Aktif' : 'Nonaktif',
                  style: TextStyle(
                    color: active ? AppTheme.safeGreen : AppTheme.sosRed,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  student.studentClass.isEmpty
                      ? 'Kelas belum diisi'
                      : 'Kelas ${student.studentClass}',
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (grade != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Text(
                    'Tingkat $grade',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (!active && student.deactivatedByName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Dinonaktifkan oleh ${student.deactivatedByName}',
              style: const TextStyle(
                color: AppTheme.sosRed,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _confirmToggleStudent(student),
              icon: Icon(
                active ? Icons.person_off_outlined : Icons.person_add_outlined,
                size: 17,
              ),
              label: Text(
                active ? 'Nonaktifkan Akun Siswa' : 'Aktifkan Kembali',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    active ? AppTheme.sosRed : AppTheme.safeGreen,
                side: BorderSide(
                  color: (active ? AppTheme.sosRed : AppTheme.safeGreen)
                      .withValues(alpha: 0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
