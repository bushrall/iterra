import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

enum BannerTone { neutral, info, warning, success }

/// Inline message box: info (cool blue), warning/error (red tint), success.
/// Meaning is carried by icon + text, not by colour alone.
class AppBanner extends StatelessWidget {
  const AppBanner({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.tone = BannerTone.neutral,
    this.actions = const [],
    this.trailing,
    this.onTap,
  });

  final AppIcons icon;
  final String title;
  final String? body;
  final BannerTone tone;
  final List<Widget> actions;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, iconColor, border) = switch (tone) {
      BannerTone.neutral => (c.surface, c.textPrimary, c.textPrimary, c.line),
      BannerTone.info => (c.infoBg, c.textPrimary, c.infoIcon, null),
      BannerTone.warning => (c.errorBg, c.error, c.error, null),
      BannerTone.success => (c.successBg, c.success, c.success, null),
    };
    final style = context.text.small.copyWith(color: fg, fontWeight: FontWeight.w600);
    final content = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: trailing != null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: AppIcon(icon, size: 18, color: iconColor)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: style),
              if (body != null) Text(body!, style: style.copyWith(fontWeight: FontWeight.w400)),
              if (body != null && tone == BannerTone.info && onTap == null) const SizedBox.shrink(),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 14, children: actions),
              ],
            ]),
          ),
          ?trailing,
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(button: true, child: GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content));
  }
}
