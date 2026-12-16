import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../models/verification_log_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';

/// Allows Guru to verify or reject Siswa profile data and view full audit history.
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == VerificationAction.verified
                ? 'Data ${student.name} diverifikasi oleh ${widget.guru.name}.'
                : 'Data ${student.name} ditolak oleh ${widget.guru.name}.',
          ),
          backgroundColor: action == VerificationAction.verified
              ? AppTheme.safeGreen
              : AppTheme.sosRed,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui verifikasi: $e'),
          backgroundColor: AppTheme.sosRed,
        ),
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
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _SubTabButton(
                  label: 'Daftar Siswa',
                  selected: !_showHistory,
                  onTap: () => setState(() => _showHistory = false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SubTabButton(
                  label: 'History Verifikasi',
                  selected: _showHistory,
                  onTap: () => setState(() => _showHistory = true),
                ),
              ),
            ],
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

        if (students.isEmpty) {
          return const Center(
            child: Text(
              'Belum ada siswa terdaftar di sekolah ini.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: students.length,
          itemBuilder: (context, index) {
            final student = students[index];
            final status = student.verificationStatus;
            final isVerified = status == VerificationAction.verified;
            final isRejected = status == VerificationAction.rejected;

            final badgeColor = isVerified
                ? AppTheme.safeGreen
                : (isRejected ? AppTheme.sosRed : Colors.orange.shade800);
            final badgeText = isVerified
                ? 'Terverifikasi'
                : (isRejected ? 'Ditolak' : 'Belum Verifikasi');

            final timeText = student.verifiedAt == null
                ? ''
                : ' · ${DateFormat('dd MMM yyyy, HH:mm').format(student.verifiedAt!.toLocal())}';

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isVerified
                      ? AppTheme.safeGreen.withValues(alpha: 0.35)
                      : (isRejected
                          ? AppTheme.sosRed.withValues(alpha: 0.35)
                          : AppTheme.border),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          student.name,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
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
                  const SizedBox(height: 4),
                  Text(
                    student.email,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  if (student.verifiedByName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${isRejected ? 'Ditolak' : 'Diverifikasi'} oleh ${student.verifiedByName}$timeText',
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _detailRow(
                    'Sekolah',
                    student.schoolName.isEmpty ? '-' : student.schoolName,
                  ),
                  _detailRow(
                    'Kelas',
                    student.studentClass.isEmpty ? '-' : student.studentClass,
                  ),
                  _detailRow(
                    'No. Siswa',
                    student.phone.isEmpty ? '-' : student.phone,
                  ),
                  _detailRow(
                    'No. Wali 1',
                    student.parentPhone1.isEmpty ? '-' : student.parentPhone1,
                  ),
                  _detailRow(
                    'No. Wali 2',
                    student.parentPhone2.isEmpty ? '-' : student.parentPhone2,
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
                          icon: const Icon(Icons.verified_outlined, size: 17),
                          label: const Text(
                            'Verifikasi',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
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
                            side: BorderSide(
                              color: AppTheme.sosRed.withValues(alpha: 0.5),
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
          },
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
          padding: const EdgeInsets.all(16),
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
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isVerified ? 'DIVERIFIKASI' : 'DITOLAK',
                          style: TextStyle(
                            color: color,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        dateStr,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Siswa: $studentLabel',
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${isVerified ? 'Diverifikasi' : 'Ditolak'} oleh: ${log.guruName}',
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (log.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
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
            );
          },
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          SizedBox(
            width: 80,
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
              style: const TextStyle(
                color: AppTheme.textPrimary,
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

class _SubTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SubTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.primary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
