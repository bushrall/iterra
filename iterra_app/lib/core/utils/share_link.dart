import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/feedback/app_toast.dart';
import '../icons/app_icons.dart';
import '../l10n/app_strings.dart';
import 'formatters.dart';
import '../../data/repositories/listing_repository.dart';
import '../../app/app_mode.dart';
import 'package:provider/provider.dart';

/// Public web links of Iterra pages, copied to the clipboard by the share
/// buttons (the toast says "Link copied", so the link must really be there).
abstract final class ShareLinks {
  static const host = 'https://iterra.dz';

  static String listing(String id) => '$host/p/$id';
  static String collection(String kind) => '$host/c/$kind';
  static String seller(String id) => '$host/u/$id';

  /// Copies a line about something in the app. The live app has no public
  /// web pages, so it does not hand out links that lead nowhere.
  static Future<void> copyText(BuildContext context, String text) async {
    final message = context.stringsNow.itemCopied;
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) AppToast.show(context, message, icon: AppIcons.copy);
  }

  /// Shares an item: its link in the demo, its name and price when live.
  static Future<void> shareListing(BuildContext context, String id) {
    if (!context.isLive) return copy(context, listing(id));
    final s = context.stringsNow;
    final l = context.read<ListingRepository>().byId(id);
    return copyText(context, s.shareItem(s.of(l.title), Formatters.amount(l.price)));
  }

  /// Copies [link] and confirms with a toast.
  static Future<void> copy(BuildContext context, String link) async {
    final message = context.stringsNow.linkCopied;
    await Clipboard.setData(ClipboardData(text: link));
    if (context.mounted) AppToast.show(context, message, icon: AppIcons.copy);
  }
}
