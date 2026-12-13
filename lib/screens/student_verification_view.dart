import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';

/// Allows Guru to review and verify the accuracy of Siswa profile data.
class StudentVerificationView extends StatelessWidget {
  final String guruSchoolName;

  const StudentVerificationView({
    super.key,
    required this.guruSchoolName,
  });

  @override
  Widget build(BuildContext context) {
    final firestoreService = FirestoreService();

    return StreamBuilder<List<UserModel>>(
      stream: firestoreService.streamUsersByRole(UserRole.siswa),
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

        if (guruSchoolName.isEmpty) {
          return const Center(
            child: Text(
              'Akun guru belum terhubung ke sekolah.',
              style: TextStyle(color: AppTheme.textSecondary),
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
              'Belum ada siswa terdaftar.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: students.length,
          itemBuilder: (context, index) {
            final student = students[index];
            final verified = student.isVerifiedByTeacher;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: verified
                      ? AppTheme.safeGreen.withValues(alpha: 0.35)
                      : AppTheme.border,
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
                          color: verified
                              ? AppTheme.safeGreen.withValues(alpha: 0.12)
                              : Colors.orange.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          verified ? 'Terverifikasi' : 'Belum Verifikasi',
                          style: TextStyle(
                            color: verified
                                ? AppTheme.safeGreen
                                : Colors.orange.shade800,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    student.email,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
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
                  SizedBox(
                    width: double.infinity,
                    child: verified
                        ? OutlinedButton.icon(
                            onPressed: () => firestoreService.setStudentVerified(
                                student.uid, false),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text('Batalkan Verifikasi'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.textSecondary,
                              side: const BorderSide(color: AppTheme.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          )
                        : ElevatedButton.icon(
                            onPressed: () => firestoreService.setStudentVerified(
                                student.uid, true),
                            icon: const Icon(Icons.verified_outlined, size: 18),
                            label: const Text(
                              'Verifikasi Data Siswa',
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
