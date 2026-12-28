import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The Iterra icon set: one weight, 1.6 px stroke on a 24 px grid
/// (copied from the design prototype). Render with [AppIcon].
enum AppIcons {
  home(r'<path d="M4 10.5 12 4l8 6.5V20h-5.5v-5.5h-5V20H4z"/>'),
  heart(r'<path d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.3 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10z"/>'),
  heartFilled(r'<path class="f" fill="currentColor" d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.3 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10z"/>'),
  plus(r'<path d="M12 5v14M5 12h14"/>'),
  minus(r'<path d="M5 12h14"/>'),
  chat(r'<path d="M4.5 5.5h15v10h-9l-4.5 3.5v-3.5H4.5z"/>'),
  user(r'<circle cx="12" cy="8.5" r="3.5"/><path d="M5 20c.8-3.6 3.6-5.5 7-5.5s6.2 1.9 7 5.5"/>'),
  search(r'<circle cx="11" cy="11" r="6"/><path d="m20 20-4.6-4.6"/>'),
  filter(r'<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/><circle cx="16" cy="7" r="2"/><circle cx="10" cy="17" r="2"/>'),
  back(r'<path d="M15 5 8 12l7 7"/>', flipsInRtl: true),
  forward(r'<path d="m9 5 7 7-7 7"/>', flipsInRtl: true),
  close(r'<path d="M6 6l12 12M18 6 6 18"/>'),
  bell(r'<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 20.5h4"/>'),
  gear(r'<circle cx="12" cy="12" r="3"/><path d="M12 3v2.5M12 18.5V21M3 12h2.5M18.5 12H21M5.6 5.6l1.8 1.8M16.6 16.6l1.8 1.8M5.6 18.4l1.8-1.8M16.6 7.4l1.8-1.8"/>'),
  pin(r'<path d="M12 21s-6.5-6-6.5-11a6.5 6.5 0 0 1 13 0c0 5-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>'),
  thumbtack(r'<path d="M9 4h6l-1 6 3 3.5H7L10 10zM12 13.5V20"/>'),
  clock(r'<circle cx="12" cy="12" r="8"/><path d="M12 7.5V12l3 2"/>'),
  check(r'<path d="m5 12.5 4.5 4.5L19 7.5"/>'),
  camera(r'<path d="M4 8h3.5L9 5.5h6L16.5 8H20v11H4z"/><circle cx="12" cy="13" r="3.5"/>'),
  image(r'<rect x="4" y="5" width="16" height="14" rx="1.5"/><path d="m4 16 5-5 4 4 2.5-2.5L20 17"/><circle cx="15.5" cy="9.5" r="1.3"/>'),
  qr(r'<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM18 14h2M14 18h2v2M18 18h2v2"/>'),
  scan(r'<path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5M4 12h16"/>'),
  shield(r'<path d="M12 3.5 19 6v5.5c0 4.3-3 7.6-7 9-4-1.4-7-4.7-7-9V6z"/><path d="m9 12 2 2 4-4"/>'),
  star(r'<path d="m12 4 2.4 5 5.4.6-4 3.7 1.1 5.3L12 16l-4.9 2.6 1.1-5.3-4-3.7 5.4-.6z"/>'),
  starFilled(r'<path fill="currentColor" d="m12 4 2.4 5 5.4.6-4 3.7 1.1 5.3L12 16l-4.9 2.6 1.1-5.3-4-3.7 5.4-.6z"/>'),
  flag(r'<path d="M6 21V4M6 4h11l-2 4 2 4H6"/>'),
  more(r'<circle cx="5.5" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="18.5" cy="12" r="1.2"/>'),
  share(r'<path d="M12 15V4M7.5 8.5 12 4l4.5 4.5M5 13v7h14v-7"/>'),
  send(r'<path d="M4.5 12 20 4.5 15 20l-3.2-6.5z"/><path d="M11.8 13.5 20 4.5"/>', flipsInRtl: true),
  tag(r'<path d="M4 4h7.5l8.5 8.5-7.5 7.5L4 11.5z"/><circle cx="8.5" cy="8.5" r="1.3"/>'),
  arrow(r'<path d="M5 12h14M13 6l6 6-6 6"/>', flipsInRtl: true),
  arrowUpRight(r'<path d="M7 17 17 7M9 7h8v8"/>', flipsInRtl: true),
  chevronDown(r'<path d="m6 9 6 6 6-6"/>'),
  sort(r'<path d="M8 5v14M4.5 8.5 8 5l3.5 3.5M16 19V5M12.5 15.5 16 19l3.5-3.5"/>'),
  globe(r'<circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4c2.5 2.6 2.5 13.4 0 16M12 4c-2.5 2.6-2.5 13.4 0 16"/>'),
  lock(r'<rect x="5" y="10.5" width="14" height="9.5" rx="1.5"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 7 0v2.5"/>'),
  eye(r'<path d="M3 12s3.3-6 9-6 9 6 9 6-3.3 6-9 6-9-6-9-6z"/><circle cx="12" cy="12" r="2.6"/>'),
  wifiOff(r'<path d="M4 4l16 16M8.5 16a5 5 0 0 1 7 0M5 12.5a10 10 0 0 1 4-2.3M15.5 10.4A10 10 0 0 1 19 12.5M2 9a14 14 0 0 1 4-2.4M12 5.5c3.8 0 7.2 1.3 10 3.5"/><circle cx="12" cy="19.5" r=".8"/>'),
  refresh(r'<path d="M19 12a7 7 0 1 1-2-4.9M19 4.5V8h-3.5"/>'),
  trash(r'<path d="M5 7h14M10 7V5h4v2M7 7l1 13h8l1-13"/>'),
  edit(r'<path d="M5 19h4L19 9l-4-4L5 15z"/>'),
  calendar(r'<rect x="4" y="5.5" width="16" height="14" rx="1.5"/><path d="M4 10h16M8.5 3.5v4M15.5 3.5v4"/>'),
  box(r'<path d="M4 8 12 4l8 4v8l-8 4-8-4z"/><path d="m4 8 8 4 8-4M12 12v8"/>'),
  info(r'<circle cx="12" cy="12" r="8"/><path d="M12 11v5M12 8v.5"/>'),
  spark(r'<path d="M12 4c.6 3.9 2.1 5.4 6 6-3.9.6-5.4 2.1-6 6-.6-3.9-2.1-5.4-6-6 3.9-.6 5.4-2.1 6-6z"/><path d="M18.5 15.5c.2 1.3.7 1.8 2 2-1.3.2-1.8.7-2 2-.2-1.3-.7-1.8-2-2 1.3-.2 1.8-.7 2-2z"/>'),
  grid(r'<path d="M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z"/>'),
  list(r'<path d="M4 6h3M4 12h3M4 18h3M10 6h10M10 12h10M10 18h10"/>'),
  block(r'<circle cx="12" cy="12" r="8"/><path d="m6.5 6.5 11 11"/>'),
  hand(r'<path d="M3.5 13.5 8 9.5l3 1.5 3-2.5 6.5 5M8 9.5l-4.5 4M14 8.5l2.5 4.5M11 11l3.5 4.5M8.5 14l3 3"/>'),
  route(r'<circle cx="6" cy="18" r="2"/><circle cx="18" cy="6" r="2"/><path d="M8 18h6.5a3.5 3.5 0 0 0 0-7h-5a3.5 3.5 0 0 1 0-7H16"/>'),
  priceDrop(r'<path d="M7 7 17 17M17 9v8H9"/>'),
  upload(r'<path d="M12 16V5M7.5 9.5 12 5l4.5 4.5M5 15v5h14v-5"/>'),
  copy(r'<rect x="8" y="8" width="11" height="12" rx="1.5"/><path d="M5 16V4h11"/>'),
  sun(r'<circle cx="12" cy="12" r="4"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6 7 7M17 17l1.4 1.4M5.6 18.4 7 17M17 7l1.4-1.4"/>'),
  moon(r'<path d="M19 14.5A7.5 7.5 0 0 1 9.5 5a7.5 7.5 0 1 0 9.5 9.5z"/>'),
  doc(r'<path d="M6 3.5h8.5L19 8v12.5H6z"/><path d="M14 3.5V8h5M9 12h7M9 15.5h7"/>'),
  warn(r'<path d="M12 4 21 19.5H3z"/><path d="M12 10v4.5M12 17v.3"/>'),
  phone(r'<rect x="7" y="3" width="10" height="18" rx="2"/><path d="M11 18h2"/>'),
  shirt(r'<path d="M9 4 4 6.5l2 4 2-1V20h8V9.5l2 1 2-4L15 4a3 3 0 0 1-6 0z"/>'),
  chair(r'<path d="M7 4h10v8H7zM6 12h12v3H6zM7 15v5M17 15v5"/>'),
  book(r'<path d="M4.5 5.5c3-1 5.5-.5 7.5 1 2-1.5 4.5-2 7.5-1v13c-3-1-5.5-.5-7.5 1-2-1.5-4.5-2-7.5-1z"/><path d="M12 6.5v13"/>'),
  shoe(r'<path d="M3.5 16.5V9l4 1.5L10 8l4 5 5 1.5a2 2 0 0 1 1.5 2v1H3.5z"/>'),
  bag(r'<path d="M5 8h14l-1 12H6z"/><path d="M9 8V6.5a3 3 0 0 1 6 0V8"/>'),
  car(r'<path d="M4 16v-3.5L6 8h12l2 4.5V16z"/><circle cx="7.5" cy="16.5" r="1.8"/><circle cx="16.5" cy="16.5" r="1.8"/>'),
  tv(r'<rect x="3.5" y="5" width="17" height="11.5" rx="1"/><path d="M9 20h6"/>'),
  other(r'<circle cx="8" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="16" cy="12" r="1"/><rect x="3.5" y="5.5" width="17" height="13" rx="1.5"/>');

  const AppIcons(this.svgPaths, {this.flipsInRtl = false});

  /// Inner SVG markup (paths/circles) on a 24×24 view box.
  final String svgPaths;

  /// Directional icons are mirrored in right-to-left layouts.
  final bool flipsInRtl;
}

/// Draws an [AppIcons] glyph in the current (or given) colour.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 22, this.color, this.strokeWidth, this.semanticLabel});

  final AppIcons icon;
  final double size;
  final Color? color;
  final double? strokeWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color ?? Colors.black;
    final sw = strokeWidth ?? (size <= 14 ? 1.8 : 1.6);
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" '
        'stroke-width="$sw" stroke-linecap="round" stroke-linejoin="round">'
        '${icon.svgPaths.replaceAll('currentColor', '#000')}</svg>';
    Widget w = SvgPicture.string(
      svg,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
    if (icon.flipsInRtl && Directionality.of(context) == TextDirection.rtl) {
      w = Transform.flip(flipX: true, child: w);
    }
    return w;
  }
}
