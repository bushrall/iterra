import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/local/draft_local_data_source.dart';
import 'package:iterra/data/repositories/reference_repository.dart';
import 'package:iterra/features/sell/presentation/screens/sell_form_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

/// The real app with a real (in-memory) SQLite database. "Restarting" the
/// app unmounts it and boots a new one, with new repositories and
/// controllers, on the same database.
void main() {
  testWidgets('a draft saved in the sell form is still on the dashboard after a restart, and can be deleted', (tester) async {
    final db = testDatabase();
    await pumpIterra(tester, location: Routes.sell, database: db);
    await tapText(tester, const ReferenceRepository().categories.first.label.en);
    expect(find.byType(SellFormScreen), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'Linen shirt, size M');
    await tester.pump();
    await tapText(tester, en.saveDraft);
    expect(find.text(en.draftSaved), findsOneWidget);
    await unmount(tester);

    // Restart.
    await pumpIterra(tester, location: '${Routes.me}?tab=drafts', database: db);
    expect(find.text('Linen shirt, size M'), findsOneWidget);

    // Swipe it away: deleted from the database too.
    await tester.drag(find.text('Linen shirt, size M'), const Offset(-500, 0));
    await settle(tester);
    expect(find.text('Linen shirt, size M'), findsNothing);
    await unmount(tester);

    await pumpIterra(tester, location: '${Routes.me}?tab=drafts', database: db);
    expect(find.text('Linen shirt, size M'), findsNothing);
    late final int left;
    await DraftLocalDataSource(db).count().then((n) => left = n);
    await tester.pump();
    expect(left, 2, reason: 'only the two demo drafts remain');
    await unmount(tester);
  });
}
