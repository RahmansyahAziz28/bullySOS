import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/bully_report_model.dart';

/// Generates a formatted PDF document for a bully report and saves it to Download/SYLVA.
class ReportPdfService {
  static const MethodChannel _storageChannel =
      MethodChannel('id.safealert.bullyfy/storage');

  static Future<String> saveReportAsPdf(BullyReportModel report) async {
    final pdf = pw.Document();
    final dateStr =
        DateFormat('dd MMM yyyy, HH:mm:ss').format(report.createdAt.toLocal());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#1565C0'),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LAPORAN BULLYING - SYLVA',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'System for Linking Violence and Abuse',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      report.schoolName.isEmpty
                          ? 'Sekolah'
                          : report.schoolName,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  dateStr,
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          _sectionTitle('Informasi Pelapor'),
          _infoRow('Nama Pelapor', report.reporterName),
          _infoRow(
            'Kelas',
            report.reporterClass.isEmpty ? '-' : report.reporterClass,
          ),
          _infoRow('Jenis Laporan', report.category),
          _infoRow('Tanggal Laporan', dateStr),
          pw.SizedBox(height: 18),
          _sectionTitle('Detail Kejadian (5W1H)'),
          if (report.has5W1H) ...[
            _block('What (Apa yang terjadi?)', report.what),
            _block('Who (Siapa yang terlibat?)', report.who),
            _block('When (Kapan kejadiannya?)', report.whenOccurred),
            _block('Where (Di mana lokasi kejadian?)', report.whereOccurred),
            _block('Why (Mengapa bisa terjadi?)', report.why),
            _block('How (Bagaimana kronologinya?)', report.how),
          ] else
            _block('Deskripsi Kejadian', report.description),
        ],
      ),
    );

    final bytes = await pdf.save();
    final safeName = report.reporterName
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .toLowerCase();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'laporan_${safeName}_$ts.pdf';

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    if (!kIsWeb && Platform.isAndroid) {
      try {
        final savedPath = await _storageChannel.invokeMethod<String>(
          'savePdfToDownloads',
          {'sourcePath': tempFile.path, 'fileName': fileName},
        );
        if (savedPath != null) {
          try {
            await tempFile.delete();
          } catch (_) {}
          return savedPath;
        }
      } catch (_) {
        // Fall through to app documents fallback
      }
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final outDir = Directory('${docsDir.path}/reports');
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
    final fallbackFile = await tempFile.copy('${outDir.path}/$fileName');
    try {
      await tempFile.delete();
    } catch (_) {}
    return fallbackFile.path;
  }

  static pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 13,
          fontWeight: pw.FontWeight.bold,
          color: PdfColor.fromHex('#1565C0'),
        ),
      ),
    );
  }

  static pw.Widget _infoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 120,
            child: pw.Text(
              '$label:',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
            ),
          ),
          pw.Expanded(
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }

  static pw.Widget _block(String label, String value) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: PdfColor.fromHex('#1565C0'),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value.isEmpty ? '-' : value,
            style: const pw.TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }
}
