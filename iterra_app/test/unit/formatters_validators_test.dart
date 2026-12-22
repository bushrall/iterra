import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/utils/formatters.dart';
import 'package:iterra/core/utils/validators.dart';

void main() {
  group('Formatters', () {
    test('amount groups thousands with spaces', () {
      expect(Formatters.amount(8500), '8\u00A0500');
      expect(Formatters.amount(120000), '120\u00A0000');
      expect(Formatters.amount(950), '950');
      expect(Formatters.amount(-1200), '−1\u00A0200');
    });

    test('catalogue pads to four digits', () => expect(Formatters.catalogue(241), 'Nº 0241'));
    test('countdown shows mm:ss', () => expect(Formatters.countdown(65), '01:05'));
    test('percentDelta is signed and rounded', () {
      expect(Formatters.percentDelta(88, 100), '−12%');
      expect(Formatters.percentDelta(110, 100), '+10%');
      expect(Formatters.percentDelta(100, 100), '0%');
    });
  });

  group('Validators', () {
    final v = Validators(const AppStrings(AppLanguage.en));

    test('email', () {
      expect(v.email('meriem.a@mail.dz'), isNull);
      expect(v.email('meriem@'), isNotNull);
      expect(v.email(''), isNotNull);
    });

    test('price must be a positive number', () {
      expect(v.price('8500'), isNull);
      expect(v.price(''), isNotNull);
    });

    test('password strength grows with length and variety', () {
      expect(Validators.passwordStrength('abc'), lessThan(Validators.passwordStrength('Second-Life-2026')));
    });
  });

  group('AppStrings', () {
    test('returns the string for each language', () {
      expect(const AppStrings(AppLanguage.en).cancel, 'Cancel');
      expect(const AppStrings(AppLanguage.fr).cancel, 'Annuler');
      expect(const AppStrings(AppLanguage.ar).cancel, 'إلغاء');
      expect(const AppStrings(AppLanguage.ar).isRtl, isTrue);
    });
  });
}
