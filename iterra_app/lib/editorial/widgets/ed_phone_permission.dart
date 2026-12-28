import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/notifications/phone_notifications.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import 'ed_page.dart';
import 'ed_text.dart';

/// Whether this phone shows Iterra's notifications, and the one thing that
/// can be done about it: the system's own dialog the first time, the phone's
/// settings after a refusal. Nothing to do once they are allowed.
class EdPhonePermission extends StatelessWidget {
  const EdPhonePermission({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ink = context.ed.c.isDark ? context.ed.c.ink : EdPalette.ink;
    final phone = context.watch<PhoneNotifications>();
    return switch (phone.permission) {
      PhonePermission.unknown => const SizedBox.shrink(),
      PhonePermission.granted => EdNotice(tone: EdTone.success, icon: AppIcons.check, title: s.permAllowed, body: s.permAllowedBody),
      PhonePermission.notAsked => EdNotice(
          tone: EdTone.info,
          icon: AppIcons.bell,
          title: s.permNotAsked,
          body: s.permNotAskedBody,
          actions: [EdLabelButton(label: s.enableNotifications, underline: true, color: ink, onTap: phone.request)],
        ),
      PhonePermission.denied => EdNotice(
          tone: EdTone.warning,
          icon: AppIcons.bell,
          title: s.permRefused,
          body: s.permRefusedBody,
          actions: [EdLabelButton(label: s.openPhoneSettings, underline: true, color: ink, onTap: phone.openSettings)],
        ),
    };
  }
}
