import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../widgets/reset_countdown_card.dart';

/// Modern Super Admin maintenance panel for annual database reset.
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
                '• Seluruh daftar sekolah\n'
                '• Seluruh riwayat sinyal SOS\n'
                '• Seluruh laporan bullying\n'
                '• Seluruh history verifikasi\n'
                '• Seluruh akun Siswa & Guru (hanya akun Super Admin yang tersisa)\n\n'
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
                  setDialogState(
                    () => errorText = 'Ketik kata RESET dengan benar.',
                  );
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
      AppTheme.showSnackbar(
        context,
        'Reset selesai: ${result['schools']} sekolah, ${result['users']} akun, ${result['sos']} SOS, ${result['reports']} laporan, ${result['logs']} log dihapus.',
      );
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal mereset database: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _firestoreService.streamMaintenanceStatus(),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final lastAt = data?['lastResetAt'] is Timestamp
            ? (data!['lastResetAt'] as Timestamp).toDate().toLocal()
            : null;
        final lastBy = data?['lastResetBy'] as String? ?? '';

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            const ResetCountdownCard(),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.history_rounded,
                      color: AppTheme.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Status Reset Terakhir',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lastAt == null
                              ? 'Belum pernah dilakukan reset tahunan'
                              : '${DateFormat('dd MMM yyyy, HH:mm').format(lastAt)}${lastBy.isEmpty ? '' : ' · oleh $lastBy'}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Danger Zone Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.sosRed.withValues(alpha: 0.35),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.sosRed.withValues(alpha: 0.05),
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
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppTheme.sosRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.delete_sweep_rounded,
                          color: AppTheme.sosRed,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reset Database Tahunan',
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Zona berbahaya — tidak dapat dibatalkan',
                              style: TextStyle(
                                color: AppTheme.sosRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Reset otomatis dijalankan setiap 1 Januari pukul 00:00 WIB oleh GitHub Actions (menghapus seluruh data Firestore & akun Firebase Auth kecuali akun Super Admin). Tombol di bawah ini untuk reset Firestore manual darurat.',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                      height: 1.5,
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
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.sosRed,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Catatan: Penghapusan akun login Firebase Auth milik user lain tidak dapat dilakukan langsung dari HP. Setelah reset Firestore, akun Auth lama dapat dibersihkan lewat Firebase Console → Authentication bila diperlukan.',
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
