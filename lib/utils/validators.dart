class Validators {
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Masukkan email';
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Format email tidak valid (cth: nama@gmail.com)';
    }
    return null;
  }
}
