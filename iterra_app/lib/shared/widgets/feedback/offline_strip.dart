import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../app/live_sync.dart';

/// "Offline · showing saved copy" pill. Renders nothing while online.
class OfflineStrip extends StatelessWidget {
  const OfflineStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final online = context.select<AppSettingsController, bool>((s) => s.isOnline);
    if (online) return const SizedBox.shrink();
    final c = context.colors;
    final fg = c.onPrimary;
    final settings = context.read<AppSettingsController>();
    final sync = context.read<LiveSync?>();
    // The live app finds out by asking the server again.
    void retry() => sync == null ? settings.setOnline(true) : unawaited(sync.refresh());
    return Semantics(
      liveRegion: true,
      button: true,
      hint: context.strings.reconnect,
      onTap: retry,
      child: GestureDetector(
        onTap: retry,
        child: Container(
        height: 30,
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        decoration: BoxDecoration(color: c.primary, borderRadius: AppRadius.pillAll),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIcon(AppIcons.wifiOff, size: 14, color: fg),
          const SizedBox(width: 8),
          Text(context.strings.offlineStrip, style: context.text.label.copyWith(fontSize: 11, color: fg)),
        ]),
        ),
      ),
    );
  }
}
