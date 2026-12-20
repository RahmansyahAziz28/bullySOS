import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../models/verification_log_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';

/// Modern Guru view for verifying/rejecting Siswa profile data + audit history.
class StudentVerificationView extends StatefulWidget {
  final UserModel guru;

  const StudentVerificationView({
    super.key,
    required this.guru,
  });

  @override
  State<StudentVerificationView> createState() =>
      _StudentVerificationViewState();
}

class _StudentVerificationViewState extends State<StudentVerificationView> {
  final _firestoreService = FirestoreService();
  bool _showHistory = false;
  String _filter = 'all';

  Future<void> _handleAction(UserModel student, String action) async {
    String note = '';

    if (action == VerificationAction.rejected) {
      final noteCtrl = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Tolak Data ${student.name}?',
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          content: TextField(
            controller: noteCtrl,
            maxLines: 2,
            style: const TextStyle(color: AppTheme.textPrimary),
            decoration: AppTheme.inputDecoration(
              label: 'Alasan penolakan (opsional)',
              icon: Icons.note_alt_outlined,
            ),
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
                backgroundColor: AppTheme.sosRed,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Tolak'),
            ),
          ],
        ),
      );
      note = noteCtrl.text;
      noteCtrl.dispose();
      if (confirmed != true) return;
    }

    try {
      await _firestoreService.setStudentVerification(
        student: student,
        guru: widget.guru,
        action: action,
        note: note,
      );
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        action == VerificationAction.verified
            ? 'Data ${student.name} berhasil diverifikasi.'
            : 'Data ${student.name} ditolak.',
        isError: action != VerificationAction.verified,
      );
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal memperbarui verifikasi: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final guruSchoolName = widget.guru.schoolName;
    if (guruSchoolName.isEmpty) {
      return const Center(
        child: Text(
          'Akun guru belum terhubung ke sekolah.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _SegmentBtn(
                    label: 'Daftar Siswa',
                    icon: Icons.school_outlined,
                    selected: !_showHistory,
                    onTap: () => setState(() => _showHistory = false),
                  ),
                ),
                Expanded(
                  child: _SegmentBtn(
                    label: 'History Verifikasi',
                    icon: Icons.history_rounded,
                    selected: _showHistory,
                    onTap: () => setState(() => _showHistory = true),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _showHistory
              ? _buildHistoryList(guruSchoolName)
              : _buildStudentsList(guruSchoolName),
        ),
      ],
    );
  }

  Widget _buildStudentsList(String guruSchoolName) {
    return StreamBuilder<List<UserModel>>(
      stream: _firestoreService.streamUsersByRole(UserRole.siswa),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Gagal memuat daftar siswa.',
              style: TextStyle(color: AppTheme.sosRed),
            ),
          );
        }

        final allStudents = snapshot.data ?? [];
        final students = allStudents
            .where((s) =>
                s.schoolName.toLowerCase() == guruSchoolName.toLowerCase())
            .toList();

        final pendingCount = students
            .where((s) => s.verificationStatus == VerificationAction.pending)
            .length;
        final verifiedCount = students
            .where((s) => s.verificationStatus == VerificationAction.verified)
            .length;
        final rejectedCount = students
            .where((s) => s.verificationStatus == VerificationAction.rejected)
            .length;

        final filtered = _filter == 'all'
            ? students
            : students.where((s) => s.verificationStatus == _filter).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    label: 'Menunggu',
                    value: '$pendingCount',
                    color: Colors.orange.shade800,
                    selected: _filter == VerificationAction.pending,
                    onTap: () => setState(() => _filter =
                        _filter == VerificationAction.pending
                            ? 'all'
                            : VerificationAction.pending),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    label: 'Terverifikasi',
                    value: '$verifiedCount',
                    color: AppTheme.safeGreen,
                    selected: _filter == VerificationAction.verified,
                    onTap: () => setState(() => _filter =
                        _filter == VerificationAction.verified
                            ? 'all'
                            : VerificationAction.verified),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    label: 'Ditolak',
                    value: '$rejectedCount',
                    color: AppTheme.sosRed,
                    selected: _filter == VerificationAction.rejected,
                    onTap: () => setState(() => _filter =
                        _filter == VerificationAction.rejected
                            ? 'all'
                            : VerificationAction.rejected),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.fact_check_outlined,
                        size: 40, color: AppTheme.textSecondary),
                    const SizedBox(height: 10),
                    Text(
                      students.isEmpty
                          ? 'Belum ada siswa terdaftar di sekolah ini.'
                          : 'Tidak ada siswa pada filter ini.',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...filtered.map((student) {
                final status = student.verificationStatus;
                final isVerified = status == VerificationAction.verified;
                final isRejected = status == VerificationAction.rejected;

                final badgeColor = isVerified
                    ? AppTheme.safeGreen
                    : (isRejected ? AppTheme.sosRed : Colors.orange.shade800);
                final badgeText = isVerified
                    ? 'Terverifikasi'
                    : (isRejected ? 'Ditolak' : 'Menunggu');

                final initials = student.name.trim().isEmpty
                    ? 'S'
                    : student.name.trim()[0].toUpperCase();
                final timeText = student.verifiedAt == null
                    ? ''
                    : ' · ${DateFormat('dd MMM yyyy, HH:mm').format(student.verifiedAt!.toLocal())}';

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.border),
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
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppTheme.primarySoft,
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  student.name,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                color: badgeColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            _detailRow(
                              'Kelas',
                              student.studentClass.isEmpty
                                  ? '-'
                                  : student.studentClass,
                            ),
                            _detailRow(
                              'No. Siswa',
                              student.phone.isEmpty ? '-' : student.phone,
                            ),
                            _detailRow(
                              'No. Wali 1',
                              student.parentPhone1.isEmpty
                                  ? '-'
                                  : student.parentPhone1,
                            ),
                            _detailRow(
                              'No. Wali 2',
                              student.parentPhone2.isEmpty
                                  ? '-'
                                  : student.parentPhone2,
                            ),
                            if (student.verifiedByName.isNotEmpty)
                              _detailRow(
                                isRejected ? 'Ditolak' : 'Oleh',
                                '${student.verifiedByName}$timeText',
                                valueColor: badgeColor,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isVerified
                                  ? null
                                  : () => _handleAction(
                                      student, VerificationAction.verified),
                              icon: const Icon(Icons.check_rounded, size: 17),
                              label: const Text(
                                'Verifikasi',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isRejected
                                  ? null
                                  : () => _handleAction(
                                      student, VerificationAction.rejected),
                              icon: const Icon(Icons.close_rounded, size: 17),
                              label: const Text(
                                'Reject',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.sosRed,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                side: BorderSide(
                                  color: AppTheme.sosRed.withValues(alpha: 0.45),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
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

  Widget _buildHistoryList(String guruSchoolName) {
    return StreamBuilder<List<VerificationLogModel>>(
      stream: _firestoreService.streamVerificationLogs(guruSchoolName),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          );
        }
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Gagal memuat history verifikasi.',
              style: TextStyle(color: AppTheme.sosRed),
            ),
          );
        }

        final logs = snapshot.data ?? [];
        if (logs.isEmpty) {
          return const Center(
            child: Text(
              'Belum ada riwayat verifikasi atau penolakan.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: logs.length,
          itemBuilder: (context, index) {
            final log = logs[index];
            final isVerified = log.action == VerificationAction.verified;
            final color = isVerified ? AppTheme.safeGreen : AppTheme.sosRed;
            final dateStr = DateFormat('dd MMM yyyy, HH:mm:ss')
                .format(log.createdAt.toLocal());
            final studentLabel = log.studentClass.isEmpty
                ? log.studentName
                : '${log.studentName} (${log.studentClass})';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isVerified
                          ? Icons.verified_rounded
                          : Icons.cancel_rounded,
                      color: color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                studentLabel,
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              dateStr,
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${isVerified ? 'Diverifikasi' : 'Ditolak'} oleh ${log.guruName}',
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (log.note.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Catatan: ${log.note}',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _detailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? AppTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentBtn({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppTheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppTheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? color : AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
