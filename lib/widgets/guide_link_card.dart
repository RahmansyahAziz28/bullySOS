import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/app_theme.dart';

const String kGuideFolderUrl =
    'https://drive.google.com/drive/folders/1iAIZW8x5F9Lvy-ieNPB_WItToLv6NQRR?usp=sharing';

/// Clickable card that opens the Google Drive guide folder.
class GuideLinkCard extends StatelessWidget {
  const GuideLinkCard({super.key});

  Future<void> _openGuide(BuildContext context) async {
    final uri = Uri.parse(kGuideFolderUrl);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        AppTheme.showSnackbar(
          context,
          'Tidak dapat membuka link panduan.',
          isError: true,
        );
      }
    } catch (_) {
      if (context.mounted) {
        AppTheme.showSnackbar(
          context,
          'Tidak dapat membuka link panduan.',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.primarySoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openGuide(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Panduan Aplikasi & Pelaporan',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tap untuk membuka file panduan di Google Drive',
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.open_in_new_rounded,
                color: AppTheme.primary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
