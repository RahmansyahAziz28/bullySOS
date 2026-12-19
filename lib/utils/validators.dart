class Validators {
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  static const List<String> teacherBelajarDomains = [
    '@guru.sd.belajar.id',
    '@guru.smp.belajar.id',
    '@guru.sma.belajar.id',
  ];

  /// Returns true when the email belongs to an official Indonesian teacher domain.
  static bool isTeacherBelajarEmail(String email) {
    final lower = email.trim().toLowerCase();
    return teacherBelajarDomains.any(lower.endsWith);
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Masukkan email';
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid (cth: nama@gmail.com)';
    }
    return null;
  }

  /// Validates Indonesian phone numbers (08... / 62... / +62..., 10-15 digits).
  static String? validatePhone(
    String? value, {
    String emptyMessage = 'Masukkan nomor telepon',
    bool optional = false,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return optional ? null : emptyMessage;

    if (RegExp(r'[^0-9+\-\s]').hasMatch(trimmed)) {
      return 'Nomor telepon hanya boleh berisi angka';
    }

    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10 || digits.length > 15) {
      return 'Nomor telepon harus 10–15 digit';
    }
    if (!digits.startsWith('08') && !digits.startsWith('62')) {
      return 'Gunakan awalan 08 atau +62';
    }
    return null;
  }

  /// Normalizes phone digits to `08...` for duplicate comparison.
  static String normalizePhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('62')) return '0${digits.substring(2)}';
    return digits;
  }

  static String? validateName(String? value, {String label = 'nama'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Masukkan $label';
    if (trimmed.length < 3) return 'Minimal 3 karakter';
    if (!RegExp(r'[a-zA-Z]').hasMatch(trimmed)) {
      return 'Nama harus mengandung huruf';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Masukkan password';
    if (value.trim().isEmpty) return 'Password tidak boleh hanya spasi';
    if (value.length < 6) return 'Password minimal 6 karakter';
    return null;
  }

  static String? validateRequired(
    String? value,
    String message, {
    int minLength = 1,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return message;
    if (trimmed.length < minLength) {
      return 'Minimal $minLength karakter';
    }
    return null;
  }

  /// Validates Indonesian school NPSN (8 numeric digits).
  static String? validateNpsn(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Masukkan NPSN sekolah';
    if (!RegExp(r'^\d{8}$').hasMatch(trimmed)) {
      return 'NPSN harus terdiri dari 8 digit angka';
    }
    return null;
  }
}
