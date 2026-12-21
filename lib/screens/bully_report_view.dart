import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/bully_report_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../services/report_pdf_service.dart';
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
    if (widget.user.verificationStatus == 'rejected') {
      AppTheme.showSnackbar(
        context,
        'Akun Anda ditolak dan tidak dapat mengirim laporan.',
        isError: true,
      );
      return;
    }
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
        GuideLinkCard(showPoster: !_isGuru),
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
        StreamBuilder<Set<String>>(
          stream: _isGuru
              ? _firestoreService
                  .streamRejectedStudentUids(widget.user.schoolName)
              : Stream.value(const <String>{}),
          initialData: const <String>{},
          builder: (context, rejectedSnap) {
            final rejectedUids = rejectedSnap.data ?? const <String>{};
            return StreamBuilder<List<BullyReportModel>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppTheme.primary),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return const Text(
                    'Gagal memuat laporan.',
                    style: TextStyle(color: AppTheme.sosRed),
                  );
                }
                final allReports = snapshot.data ?? [];
                final reports = _isGuru
                    ? allReports
                        .where((r) => !rejectedUids.contains(r.reporterUid))
                        .toList()
                    : allReports;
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
                  children: reports
                      .map(
                        (r) => _ExpandableReportCard(
                          report: r,
                          isGuru: _isGuru,
                        ),
                      )
                      .toList(),
                );
              },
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
}

class _ExpandableReportCard extends StatefulWidget {
  final BullyReportModel report;
  final bool isGuru;

  const _ExpandableReportCard({
    required this.report,
    required this.isGuru,
  });

  @override
  State<_ExpandableReportCard> createState() => _ExpandableReportCardState();
}

class _ExpandableReportCardState extends State<_ExpandableReportCard> {
  bool _expanded = false;
  bool _downloading = false;

  Future<void> _downloadPdf() async {
    setState(() => _downloading = true);
    try {
      final path = await ReportPdfService.saveReportAsPdf(widget.report);
      if (!mounted) return;
      AppTheme.showSnackbar(context, 'PDF berhasil disimpan: $path');
    } catch (e) {
      if (!mounted) return;
      AppTheme.showSnackbar(context, 'Gagal membuat PDF: $e', isError: true);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    final dateStr =
        DateFormat('dd MMM yyyy, HH:mm').format(r.createdAt.toLocal());
    final reporterInfo = r.reporterClass.isEmpty
        ? r.reporterName
        : '${r.reporterName} (${r.reporterClass})';
    final previewText = r.has5W1H ? r.what : r.description;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _expanded
              ? AppTheme.primary.withValues(alpha: 0.45)
              : AppTheme.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: _expanded ? 0.08 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Compact Header (always neat regardless of text length)
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppTheme.primary,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                  if (widget.isGuru) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: AppTheme.primarySoft,
                          child: Text(
                            r.reporterName.trim().isEmpty
                                ? 'S'
                                : r.reporterName.trim()[0].toUpperCase(),
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            reporterInfo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!_expanded && previewText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      previewText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (!_expanded &&
                      (r.whereOccurred.isNotEmpty ||
                          r.whenOccurred.isNotEmpty)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (r.whereOccurred.isNotEmpty)
                          _metaChip(Icons.place_outlined, r.whereOccurred),
                        if (r.whenOccurred.isNotEmpty)
                          _metaChip(Icons.schedule_rounded, r.whenOccurred),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Expanded 5W1H Accordion Body
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1, color: AppTheme.border),
                  const SizedBox(height: 12),
                  if (r.has5W1H) ...[
                    _block5W1H('What (Apa yang terjadi?)', r.what),
                    _block5W1H('Who (Siapa yang terlibat?)', r.who),
                    _block5W1H('When (Kapan kejadiannya?)', r.whenOccurred),
                    _block5W1H(
                        'Where (Di mana lokasi kejadian?)', r.whereOccurred),
                    _block5W1H('Why (Mengapa bisa terjadi?)', r.why),
                    _block5W1H('How (Bagaimana kronologinya?)', r.how),
                  ] else
                    _block5W1H('Deskripsi Kejadian', r.description),
                  if (widget.isGuru) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _downloading ? null : _downloadPdf,
                            icon: _downloading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.picture_as_pdf_rounded,
                                    size: 17),
                            label: Text(
                              _downloading ? 'Membuat PDF...' : 'Download PDF',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  BullyReportDetailScreen(report: r),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.primary,
                            side: const BorderSide(color: AppTheme.border),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Icon(Icons.open_in_full_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String text) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 160),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.primary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _block5W1H(String title, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
