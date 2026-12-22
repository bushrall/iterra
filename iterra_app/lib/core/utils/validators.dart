import '../l10n/app_strings.dart';

/// Form validators. Each returns null when valid, otherwise an error message.
class Validators {
  const Validators(this.s);
  final AppStrings s;

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  String? required(String? v) => (v == null || v.trim().isEmpty) ? s.errRequired : null;

  String? email(String? v) {
    if (v == null || v.trim().isEmpty) return s.errRequired;
    return _email.hasMatch(v.trim()) ? null : s.errEmail;
  }

  String? displayName(String? v) {
    if (v == null || v.trim().isEmpty) return s.errRequired;
    return v.trim().length < 2 ? s.errNameShort : null;
  }

  String? password(String? v) {
    if (v == null || v.isEmpty) return s.errRequired;
    return v.length < 8 ? s.errPasswordShort : null;
  }

  String? price(String? v) {
    final n = int.tryParse((v ?? '').replaceAll(RegExp(r'\D'), ''));
    if (n == null || n <= 0) return s.errPrice;
    return null;
  }

  /// 0..4 strength score used by the password meter.
  static int passwordStrength(String v) {
    var score = 0;
    if (v.length >= 8) score++;
    if (v.length >= 10) score++;
    if (RegExp(r'\d').hasMatch(v) && RegExp(r'[A-Za-z]').hasMatch(v)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(v) || RegExp(r'[A-Z]').hasMatch(v)) score++;
    return score;
  }
}
