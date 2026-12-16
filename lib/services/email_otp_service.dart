import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

// Isi kredensial gratis dari dashboard https://dashboard.emailjs.com/
const String kEmailJsServiceId = 'YOUR_EMAILJS_SERVICE_ID';
const String kEmailJsTemplateId = 'YOUR_EMAILJS_TEMPLATE_ID';
const String kEmailJsPublicKey = 'YOUR_EMAILJS_PUBLIC_KEY';

class EmailOtpNotConfiguredException implements Exception {
  const EmailOtpNotConfiguredException();
}

class EmailOtpService {
  static bool get isConfigured =>
      kEmailJsServiceId != 'YOUR_EMAILJS_SERVICE_ID' &&
      kEmailJsTemplateId != 'YOUR_EMAILJS_TEMPLATE_ID' &&
      kEmailJsPublicKey != 'YOUR_EMAILJS_PUBLIC_KEY' &&
      kEmailJsServiceId.isNotEmpty &&
      kEmailJsTemplateId.isNotEmpty &&
      kEmailJsPublicKey.isNotEmpty;

  /// Generates a 6-digit numeric OTP code.
  static String generateOtp() {
    final rng = Random.secure();
    final code = 100000 + rng.nextInt(900000);
    return code.toString();
  }

  /// Sends a 6-digit OTP to [toEmail] via EmailJS REST API.
  static Future<void> sendSchoolChangeOtp({
    required String toEmail,
    required String guruName,
    required String newSchoolName,
    required String otp,
  }) async {
    if (!isConfigured) {
      throw const EmailOtpNotConfiguredException();
    }

    final response = await http.post(
      Uri.parse('https://api.emailjs.com/api/v1.0/email/send'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'service_id': kEmailJsServiceId,
        'template_id': kEmailJsTemplateId,
        'user_id': kEmailJsPublicKey,
        'template_params': {
          'to_email': toEmail.trim(),
          'to_name': guruName.trim(),
          'school_name': newSchoolName.trim(),
          'otp_code': otp,
        },
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'EmailJS gagal (${response.statusCode}): ${response.body}',
      );
    }
  }
}
