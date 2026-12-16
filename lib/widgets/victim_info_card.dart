import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/sos_session_model.dart';
import '../utils/app_theme.dart';

class VictimInfoCard extends StatelessWidget {
  final SosSessionModel session;
  final double? distanceKm;
  final String? formattedDistance;
  final VoidCallback onNavigate;

  const VictimInfoCard({
    super.key,
    required this.session,
    this.distanceKm,
    this.formattedDistance,
    required this.onNavigate,
  });

  Future<void> _callNumber(BuildContext context, String phone) async {
    final cleaned = phone.trim();
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka aplikasi telepon.'),
          backgroundColor: AppTheme.sosRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeFormatted =
        DateFormat('dd MMM yyyy, HH:mm:ss').format(session.timestamp.toLocal());

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD32F2F),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  session.isActive ? 'SOS ACTIVE' : 'SOS SELESAI',
                  style: TextStyle(
                    color: session.isActive
                        ? const Color(0xFFD32F2F)
                        : Colors.orange,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const Spacer(),
                if (session.victimClass.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Kelas ${session.victimClass}',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              session.victimName,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _InfoChip(
                  icon: Icons.access_time_rounded,
                  label: 'Updated $timeFormatted',
                ),
                if (formattedDistance != null) ...[
                  const SizedBox(width: 10),
                  _InfoChip(
                    icon: Icons.straighten_rounded,
                    label: formattedDistance!,
                  ),
                ],
              ],
            ),
            if (session.victimPhone.isNotEmpty ||
                session.victimParentPhone1.isNotEmpty ||
                session.victimParentPhone2.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  children: [
                    if (session.victimPhone.isNotEmpty)
                      _PhoneRow(
                        label: 'No. Siswa',
                        phone: session.victimPhone,
                        onTap: () => _callNumber(context, session.victimPhone),
                      ),
                    if (session.victimParentPhone1.isNotEmpty)
                      _PhoneRow(
                        label: 'No. Wali 1',
                        phone: session.victimParentPhone1,
                        onTap: () =>
                            _callNumber(context, session.victimParentPhone1),
                      ),
                    if (session.victimParentPhone2.isNotEmpty)
                      _PhoneRow(
                        label: 'No. Wali 2',
                        phone: session.victimParentPhone2,
                        onTap: () =>
                            _callNumber(context, session.victimParentPhone2),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onNavigate,
                icon: const Icon(Icons.navigation_rounded, size: 20),
                label: const Text(
                  'Buka Rute di Google Maps',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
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
    );
  }
}

class _PhoneRow extends StatelessWidget {
  final String label;
  final String phone;
  final VoidCallback onTap;

  const _PhoneRow({
    required this.label,
    required this.phone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Row(
          children: [
            const Icon(Icons.phone_outlined, color: AppTheme.primary, size: 15),
            const SizedBox(width: 8),
            Text(
              '$label:',
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                phone,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(Icons.call_outlined, color: AppTheme.safeGreen, size: 16),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.primarySoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppTheme.primary, size: 13),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
