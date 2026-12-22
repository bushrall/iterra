import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_motion.dart';
import '../../../app/theme/theme_context.dart';

/// Shimmering placeholder block for loading states.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height, this.radius = 14, this.aspectRatio, this.shape = BoxShape.rectangle});
  final double? width;
  final double? height;
  final double radius;
  final double? aspectRatio;
  final BoxShape shape;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppMotion.skeleton);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppMotion.reduced(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget box = AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          shape: widget.shape,
          borderRadius: widget.shape == BoxShape.circle ? null : BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1 - 2 * _c.value + 1.5, -.3),
            end: Alignment(1 - 2 * _c.value + 1.5, .3),
            colors: [c.surface3, c.surface2, c.surface3],
            stops: const [.3, .5, .7],
          ),
        ),
      ),
    );
    if (widget.aspectRatio != null) box = AspectRatio(aspectRatio: widget.aspectRatio!, child: box);
    return ExcludeSemantics(child: box);
  }
}
