import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/activity_log_model.dart';
import '../services/firestore_service.dart';
import '../utils/app_theme.dart';
import '../widgets/modern_ui.dart';

/// Unified audit history view for all CRUD (School, Admin), student deactivation,
/// and verification logs.
class ActivityHistoryView extends StatefulWidget {
  final String? schoolFilter;

  const ActivityHistoryView({
    super.key,
    this.schoolFilter,
  });

  @override
  State<ActivityHistoryView> createState() => _ActivityHistoryViewState();
}

class _ActivityHistoryViewState extends State<ActivityHistoryView> {
  final _firestoreService = FirestoreService();
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _categoryFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final schoolScope = (widget.schoolFilter ?? '').trim();

    return StreamBuilder<List<ActivityLogModel>>(
      stream: _firestoreService.streamActivityLogs(
        schoolName: schoolScope.isEmpty ? null : schoolScope,
      ),
      builder: (context, snapshot) {
        final logs = snapshot.data ?? [];
        final q = _searchQuery.trim().toLowerCase();

        final filtered = logs.where((l) {
          if (_categoryFilter != 'all' && l.category != _categoryFilter) {
            return false;
          }
          if (q.isEmpty) return true;
          return l.title.toLowerCase().contains(q) ||
              l.detail.toLowerCase().contains(q) ||
              l.actorName.toLowerCase().contains(q) ||
              l.schoolName.toLowerCase().contains(q);
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            ModernHeroBanner(
              icon: Icons.history_rounded,
              title: 'Riwayat Aktivitas',
              subtitle: schoolScope.isEmpty
                  ? 'Log terpusat seluruh CRUD Sekolah, Admin, Status Siswa, dan Verifikasi.'
                  : 'Log aktivitas untuk $schoolScope',
              bottom: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.22)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.receipt_long_rounded,
                        color: Colors.white, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '${logs.length} Total Aktivitas',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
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
                hintText: 'Cari aktivitas, aktor, atau sekolah...',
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
                  borderSide:
                      const BorderSide(color: AppTheme.primary, width: 1.6),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('Semua', 'all'),
                  if (schoolScope.isEmpty) ...[
                    const SizedBox(width: 8),
                    _chip('Sekolah', ActivityCategory.school),
                    const SizedBox(width: 8),
                    _chip('Admin', ActivityCategory.admin),
                  ],
                  const SizedBox(width: 8),
                  _chip('Status Siswa', ActivityCategory.studentStatus),
                  const SizedBox(width: 8),
                  _chip('Verifikasi', ActivityCategory.verification),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ModernSectionHeader(
              title: 'Log Terbaru',
              trailing: Text(
                '${filtered.length} catatan',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              )
            else if (snapshot.hasError)
              const ModernEmptyState(
                icon: Icons.error_outline_rounded,
                accentColor: AppTheme.sosRed,
                title: 'Gagal Memuat Riwayat',
                subtitle: 'Periksa koneksi internet lalu coba lagi.',
              )
            else if (logs.isEmpty)
              const ModernEmptyState(
                icon: Icons.history_toggle_off_rounded,
                title: 'Belum Ada Riwayat Aktivitas',
                subtitle:
                    'Setiap perubahan CRUD sekolah/admin, nonaktifkan siswa, dan verifikasi akan tercatat otomatis di sini.',
              )
            else if (filtered.isEmpty)
              const ModernEmptyState(
                icon: Icons.search_off_rounded,
                title: 'Tidak Ada Catatan Cocok',
                subtitle: 'Coba ubah filter kategori atau kata kunci pencarian.',
              )
            else
              ...filtered.map(_buildLogCard),
          ],
        );
      },
    );
  }

  Widget _chip(String label, String value) {
    final selected = _categoryFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _categoryFilter = value),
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

  Color _accentFor(ActivityLogModel log) {
    if (log.action == 'deactivate' ||
        log.action == 'bulk_deactivate' ||
        log.action == 'rejected') {
      return AppTheme.sosRed;
    }
    if (log.action == 'activate' ||
        log.action == 'verified' ||
        log.action == 'create') {
      return AppTheme.safeGreen;
    }
    return AppTheme.primary;
  }

  IconData _iconFor(ActivityLogModel log) {
    switch (log.category) {
      case ActivityCategory.school:
        return Icons.school_rounded;
      case ActivityCategory.admin:
        return Icons.admin_panel_settings_rounded;
      case ActivityCategory.studentStatus:
        return log.action == 'activate'
            ? Icons.person_add_alt_1_rounded
            : Icons.person_off_rounded;
      case ActivityCategory.verification:
      default:
        return log.action == 'rejected'
            ? Icons.cancel_outlined
            : Icons.verified_user_rounded;
    }
  }

  Widget _buildLogCard(ActivityLogModel log) {
    final accent = _accentFor(log);
    final dateStr =
        DateFormat('dd MMM yyyy, HH:mm').format(log.createdAt.toLocal());

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration(radius: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_iconFor(log), color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        ActivityCategory.label(log.category),
                        style: TextStyle(
                          color: accent,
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
                const SizedBox(height: 6),
                Text(
                  log.title,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (log.detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    log.detail,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Oleh: ${log.actorName.isEmpty ? 'Sistem' : log.actorName}'
                  '${log.schoolName.isEmpty ? '' : ' · ${log.schoolName}'}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
