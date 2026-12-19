import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/bully_report_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/guide_link_card.dart';
import 'bully_report_detail_screen.dart';

/// Menu "Lapor Bully":
/// - Siswa: submit a 5W1H report (jenis laporan + What, Who, When, Where, Why, How).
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

  final _whatCtrl = TextEditingController();
  final _whoCtrl = TextEditingController();
  final _whenCtrl = TextEditingController();
  final _whereCtrl = TextEditingController();
  final _whyCtrl = TextEditingController();
  final _howCtrl = TextEditingController();

  String _selectedCategory = BullyCategory.fisik;
  bool _isSubmitting = false;

  bool get _isGuru => widget.user.role == UserRole.guru;

  @override
  void dispose() {
    _whatCtrl.dispose();
    _whoCtrl.dispose();
    _whenCtrl.dispose();
    _whereCtrl.dispose();
    _whyCtrl.dispose();
    _howCtrl.dispose();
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
        what: _whatCtrl.text,
        who: _whoCtrl.text,
        whenOccurred: _whenCtrl.text,
        whereOccurred: _whereCtrl.text,
        why: _whyCtrl.text,
        how: _howCtrl.text,
      );
      _whatCtrl.clear();
      _whoCtrl.clear();
      _whenCtrl.clear();
      _whereCtrl.clear();
      _whyCtrl.clear();
      _howCtrl.clear();
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Laporan bullying (5W1H) berhasil dikirim ke Guru.',
      );
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(
        context,
        'Gagal mengirim laporan: $e',
        isError: true,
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
        const GuideLinkCard(),
        const SizedBox(height: 16),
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
                    'Lapor Tindakan Bullying (5W1H)',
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
                  const SizedBox(height: 12),
                  _field5W1H(
                    controller: _whatCtrl,
                    label: 'What (Apa yang terjadi?)',
                    icon: Icons.help_outline_rounded,
                    minLength: 5,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  _field5W1H(
                    controller: _whoCtrl,
                    label: 'Who (Siapa pelaku/korban/saksi?)',
                    icon: Icons.people_outline_rounded,
                    minLength: 3,
                  ),
                  const SizedBox(height: 12),
                  _field5W1H(
                    controller: _whenCtrl,
                    label: 'When (Kapan kejadiannya?)',
                    icon: Icons.schedule_rounded,
                    minLength: 3,
                  ),
                  const SizedBox(height: 12),
                  _field5W1H(
                    controller: _whereCtrl,
                    label: 'Where (Di mana lokasi kejadian?)',
                    icon: Icons.place_outlined,
                    minLength: 3,
                  ),
                  const SizedBox(height: 12),
                  _field5W1H(
                    controller: _whyCtrl,
                    label: 'Why (Mengapa bisa terjadi?)',
                    icon: Icons.psychology_outlined,
                    minLength: 5,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  _field5W1H(
                    controller: _howCtrl,
                    label: 'How (Bagaimana kronologi kejadiannya?)',
                    icon: Icons.description_outlined,
                    minLength: 10,
                    maxLines: 3,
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

                return InkWell(
                  onTap: _isGuru
                      ? () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  BullyReportDetailScreen(report: r),
                            ),
                          )
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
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
                        if (r.has5W1H) ...[
                          _itemRow('What', r.what),
                          _itemRow('Who', r.who),
                          _itemRow('When', r.whenOccurred),
                          _itemRow('Where', r.whereOccurred),
                          _itemRow('Why', r.why),
                          _itemRow('How', r.how),
                        ] else
                          Text(
                            r.description,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                        if (_isGuru) ...[
                          const SizedBox(height: 10),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Icon(Icons.picture_as_pdf_outlined,
                                  size: 15, color: AppTheme.primary),
                              SizedBox(width: 4),
                              Text(
                                'Tap untuk detail & download PDF',
                                style: TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _field5W1H({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int minLength = 3,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: AppTheme.textPrimary),
      validator: (v) => Validators.validateRequired(
        v,
        'Kolom ini wajib diisi',
        minLength: minLength,
      ),
      decoration: AppTheme.inputDecoration(label: label, icon: icon),
    );
  }

  Widget _itemRow(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 13,
            height: 1.4,
          ),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
