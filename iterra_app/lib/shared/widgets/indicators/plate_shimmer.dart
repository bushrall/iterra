import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_motion.dart';

/// One shared, slow light sweep for every product colour block (so dozens of
/// plates cost one animation). Disabled when the OS asks to reduce motion.
class PlateShimmerScope extends StatefulWidget {
  const PlateShimmerScope({super.key, required this.child});
  final Widget child;

  static Animation<double>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PlateShimmer>()?.animation;

  @override
  State<PlateShimmerScope> createState() => _PlateShimmerScopeState();
}

class _PlateShimmerScopeState extends State<PlateShimmerScope> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppMotion.plateShimmer);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PlateShimmer(animation: _c, child: widget.child);
}

class _PlateShimmer extends InheritedWidget {
  const _PlateShimmer({required this.animation, required super.child});
  final Animation<double> animation;

  @override
  bool updateShouldNotify(_PlateShimmer old) => old.animation != animation;
}
