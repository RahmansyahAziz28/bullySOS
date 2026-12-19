import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';

/// Super Admin panel to perform annual database reset (wipes histories & non-superadmin accounts).
class AnnualResetView extends StatefulWidget {
  final UserModel superAdmin;

  const AnnualResetView({
    super.key,
    required this.superAdmin,
  });

  @override
  State<AnnualResetView> createState() => _AnnualResetViewState();
}

class _AnnualResetViewState extends State<AnnualResetView> {
  final _firestoreService = FirestoreService();
  bool _isResetting = false;

  Future<void> _confirmAndReset() async {
    final confirmCtrl = TextEditingController();
    String? errorText;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Reset Database Tahunan?',
            style: TextStyle(
              color: AppTheme.sosRed,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tindakan ini akan MENGHAPUS PERMANEN:\n'
                '• Seluruh riwayat sinyal SOS\n'
                '• Seluruh laporan bullying\n'
                '• Seluruh history verifikasi\n'
                '• Seluruh profil akun Siswa & Guru (akun Super Admin tetap aman)\n\n'
                'Ketik RESET untuk melanjutkan:',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmCtrl,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                decoration: AppTheme.inputDecoration(
                  label: 'Ketik RESET',
                  icon: Icons.warning_amber_rounded,
                ).copyWith(errorText: errorText),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal',
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                if (confirmCtrl.text.trim().toUpperCase() != 'RESET') {
                  setDialogState(() => errorText = 'Ketik kata RESET dengan benar.');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.sosRed,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Hapus Semua Data'),
            ),
          ],
        ),
      ),
    );

    confirmCtrl.dispose();
    if (confirmed != true || !mounted) return;

    setState(() => _isResetting = true);
    try {
      final result = await _firestoreService.resetAnnualDatabase(
        superAdmin: widget.superAdmin,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reset selesai: ${result['users']} akun, ${result['sos']} SOS, ${result['reports']} laporan, ${result['logs']} log dihapus.',
          ),
          backgroundColor: AppTheme.safeGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mereset database: $e'),
          backgroundColor: AppTheme.sosRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;

    return StreamBuilder<Map<String, dynamic>?>(
      stream: _firestoreService.streamMaintenanceStatus(),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final lastYear = data?['lastResetYear'] as int?;
        final lastAt = data?['lastResetAt'] is Timestamp
            ? (data!['lastResetAt'] as Timestamp).toDate().toLocal()
            : null;
        final lastBy = data?['lastResetBy'] as String? ?? '';
        final needsAnnualReset = lastYear == null || lastYear < currentYear;

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (needsAnnualReset)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: Colors.orange.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.event_repeat_rounded,
                        color: Colors.orange.shade800),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Database belum direset untuk tahun $currentYear.',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.delete_sweep_rounded,
                          color: AppTheme.sosRed, size: 24),
                      SizedBox(width: 10),
                      Text(
                        'Reset Database Tahunan',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Digunakan setiap pergantian tahun ajaran untuk mengurangi beban database Firestore. Seluruh riwayat SOS, laporan bullying, history verifikasi, dan profil akun Siswa & Guru akan dihapus. Data Sekolah dan akun Super Admin tetap dipertahankan.',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lastAt == null
                              ? 'Reset terakhir: Belum pernah dilakukan'
                              : 'Reset terakhir: ${DateFormat('dd MMM yyyy, HH:mm').format(lastAt)}',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (lastBy.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Oleh: $lastBy',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isResetting ? null : _confirmAndReset,
                      icon: _isResetting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.restart_alt_rounded),
                      label: const Text(
                        'Reset Database Sekarang',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.sosRed,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Catatan: Penghapusan akun login Firebase Auth milik user lain tidak dapat dilakukan langsung dari HP (batasan keamanan Firebase). Setelah reset Firestore, akun lama dapat dibersihkan dari Firebase Console → Authentication bila diperlukan.',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
