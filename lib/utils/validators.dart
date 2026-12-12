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
}
