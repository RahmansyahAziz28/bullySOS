import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/bully_report_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';

/// Menu "Lapor Bully":
/// - Siswa: submit a report (jenis laporan + deskripsi) and view own reports.
/// - Guru: view incoming reports from students in the same school.
class BullyReportView extends StatefulWidget {
  final UserModel user;

  const BullyReportView({super.key, required this.user});

  @override
  State<BullyReportView> createState() => _BullyReportViewState();
}

class _BullyReportViewState extends State<BullyReportView> {
  final _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();

  String _selectedCategory = BullyCategory.fisik;
  bool _isSubmitting = false;

  bool get _isGuru => widget.user.role == UserRole.guru;

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);

    try {
      await _firestoreService.createBullyReport(
        reporterUid: widget.user.uid,
        reporterName: widget.user.name,
        reporterClass: widget.user.studentClass,
        schoolName: widget.user.schoolName,
        category: _selectedCategory,
        description: _descCtrl.text,
      );
      _descCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan bullying berhasil dikirim ke Guru.'),
          backgroundColor: AppTheme.safeGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim laporan: $e'),
          backgroundColor: AppTheme.sosRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isGuru && widget.user.schoolName.isEmpty) {
      return const Center(
        child: Text(
          'Akun guru belum terhubung ke sekolah.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }

    final stream = _isGuru
        ? _firestoreService.streamBullyReports(
            schoolName: widget.user.schoolName,
          )
        : _firestoreService.streamBullyReports(
            reporterUid: widget.user.uid,
          );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!_isGuru) ...[
          Container(
            padding: const EdgeInsets.all(18),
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
                    'Lapor Tindakan Bullying',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.user.schoolName.isEmpty
                        ? 'Laporan akan diteruskan ke Guru.'
                        : 'Laporan diteruskan ke Guru ${widget.user.schoolName}.',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    isExpanded: true,
                    decoration: AppTheme.inputDecoration(
                      label: 'Jenis Laporan',
                      icon: Icons.report_problem_outlined,
                    ),
                    items: BullyCategory.all
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat,
                              style:
                                  const TextStyle(color: AppTheme.textPrimary),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedCategory = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 4,
                    maxLength: 500,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    validator: (v) => (v == null || v.trim().length < 10)
                        ? 'Tuliskan deskripsi kejadian (minimal 10 karakter)'
                        : null,
                    decoration: AppTheme.inputDecoration(
                      label: 'Deskripsi Kejadian',
                      icon: Icons.description_outlined,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _submitReport,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: const Text(
                        'Kirim Laporan',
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
          const SizedBox(height: 22),
        ],
        Text(
          _isGuru ? 'Laporan Bullying Masuk' : 'Riwayat Laporan Saya',
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<BullyReportModel>>(
          stream: stream,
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
                'Gagal memuat laporan.',
                style: TextStyle(color: AppTheme.sosRed),
              );
            }
            final reports = snapshot.data ?? [];
            if (reports.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Text(
                  _isGuru
                      ? 'Belum ada laporan bullying dari siswa di sekolah ini.'
                      : 'Belum ada laporan yang dikirim.',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
              );
            }

            return Column(
              children: reports.map((r) {
                final dateStr = DateFormat('dd MMM yyyy, HH:mm:ss')
                    .format(r.createdAt.toLocal());
                final reporterInfo = r.reporterClass.isEmpty
                    ? r.reporterName
                    : '${r.reporterName} (${r.reporterClass})';

                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.border),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.sosRed.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              r.category,
                              style: const TextStyle(
                                color: AppTheme.sosRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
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
                      if (_isGuru) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Pelapor: $reporterInfo',
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        r.description,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          height: 1.45,
                        ),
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
