class Validators {
  static String normalizePhone(String input) {
    var digits = input.trim().replaceAll(' ', '').replaceAll('-', '').replaceAll('+', '');
    if (digits.startsWith('0') && digits.length == 10) {
      return '254${digits.substring(1)}';
    }
    if ((digits.startsWith('7') || digits.startsWith('1')) && digits.length == 9) {
      return '254$digits';
    }
    return digits;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return 'Phone is required';
    final normalized = normalizePhone(value);
    final pattern = RegExp(r'^254[17][0-9]{8}$');
    if (!pattern.hasMatch(normalized)) {
      return 'Format: 07XXXXXXXX or 2547XXXXXXXX';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 8) return 'Minimum 8 characters';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Please confirm password';
    if (value != password) return 'Passwords do not match';
    return null;
  }

  static String? name(String? value) {
    if (value == null || value.isEmpty) return 'Name is required';
    if (value.length < 2) return 'Name too short';
    return null;
  }

  static String? amount(String? value, {double min = 10, double max = 5000}) {
    if (value == null || value.isEmpty) return 'Amount is required';
    final amount = double.tryParse(value);
    if (amount == null) return 'Invalid amount';
    if (amount < min) return 'Minimum KES $min';
    if (amount > max) return 'Maximum KES $max';
    return null;
  }
}