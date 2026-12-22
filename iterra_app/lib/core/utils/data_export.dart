import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/listing_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../features/product/presentation/controllers/reports_controller.dart';
import '../../features/profile/presentation/controllers/transactions_controller.dart';
import '../../features/saved/presentation/controllers/favorites_controller.dart';
import '../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../shared/widgets/feedback/app_toast.dart';
import '../icons/app_icons.dart';
import '../l10n/app_strings.dart';
import 'app_clock.dart';

/// Settings → Privacy → "Download my data": a JSON copy of everything the
/// app knows about me (profile, listings, favourites, ledger, reports,
/// settings), saved in the app's documents folder on the phone. Where no
/// documents folder exists (tests), the copy goes to the clipboard.
abstract final class DataExport {
  static Map<String, Object?> build(BuildContext context) {
    final users = context.read<UserRepository>();
    final me = users.me;
    final session = context.read<SessionController>();
    final settings = context.read<AppSettingsController>();
    final listings = context.read<ListingRepository>();
    final lang = settings.language;
    return {
      'exportedAt': AppClock.now().toIso8601String(),
      'profile': {
        'id': me.id,
        'name': me.name,
        'email': session.email,
        'wilaya': me.wilayaId,
        'memberSince': me.memberSince,
        'verifiedHandovers': me.handovers,
        'rating': me.rating,
      },
      'listings': [
        for (final l in listings.bySeller(me.id))
          {'id': l.id, 'catalogueNo': l.catalogueNo, 'title': l.title.of(lang), 'price': l.price, 'status': l.status.name, 'photos': l.imageUrls},
      ],
      'favourites': context.read<FavoritesController>().ids.toList(),
      'transactions': [
        for (final t in context.read<TransactionsController>().all)
          {'record': t.recordNo, 'listingId': t.listingId, 'sold': t.sold, 'date': t.date, 'amount': t.amount, 'with': users.byId(t.counterpartId).name},
      ],
      'reports': [
        for (final r in context.read<ReportsController>().all) {'id': r.id, 'about': r.target.name, 'listingId': r.listingId, 'userId': r.userId, 'at': r.at.toIso8601String()},
      ],
      'settings': {'language': lang.name, 'notifications': settings.notificationsAllowed, 'dataSaver': settings.dataSaver},
    };
  }

  /// Writes the export and tells the person where it went.
  static Future<void> run(BuildContext context) async {
    final s = context.stringsNow;
    final json = const JsonEncoder.withIndent('  ').convert(build(context));
    String? path;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final stamp = AppClock.now().toIso8601String().substring(0, 10);
      final file = File('${dir.path}${Platform.pathSeparator}iterra-my-data-$stamp.json');
      await file.writeAsString(json);
      path = file.path;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: json));
    }
    if (!context.mounted) return;
    AppToast.show(context, path == null ? s.dataCopied : s.dataExported, icon: AppIcons.check);
  }
}
