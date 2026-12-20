import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../utils/app_theme.dart';

/// Live countdown banner to the next January 1 automatic database reset.
/// Shown exclusively in Super Admin screens.
class ResetCountdownCard extends StatefulWidget {
  final bool compact;

  const ResetCountdownCard({super.key, this.compact = false});

  @override
  State<ResetCountdownCard> createState() => _ResetCountdownCardState();
}

class _ResetCountdownCardState extends State<ResetCountdownCard> {
  Timer? _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetYear = _now.year + 1;
    final targetDate = DateTime(targetYear, 1, 1);
    final diff = targetDate.difference(_now);
    final days = diff.inDays < 0 ? 0 : diff.inDays;
    final hours = diff.inHours < 0 ? 0 : diff.inHours % 24;
    final minutes = diff.inMinutes < 0 ? 0 : diff.inMinutes % 60;
    final isUrgent = days <= 30;

    final accentColor = isUrgent ? const Color(0xFFE65100) : AppTheme.primary;

    if (widget.compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accentColor.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.timer_outlined, color: accentColor, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reset Otomatis: $days hari $hours jam lagi',
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'Dijadwalkan 1 Januari $targetYear · hanya akun Super Admin yang tersisa',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isUrgent
              ? [const Color(0xFFD84315), const Color(0xFFFB8C00)]
              : [AppTheme.primary, AppTheme.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.event_repeat_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reset Otomatis 1 Januari $targetYear',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'Pukul 00:00 WIB · Hanya 2 akun Super Admin yang dipertahankan',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _timeBox('$days', 'Hari')),
              const SizedBox(width: 10),
              Expanded(child: _timeBox('$hours', 'Jam')),
              const SizedBox(width: 10),
              Expanded(child: _timeBox('$minutes', 'Menit')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timeBox(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
