import 'package:material_ui/material_ui.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/cloudinary_urls.dart';
import '../../shared/widgets/indicators/avatar.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';

/// A photo that can be looked at closely: pinch, or tap twice where to look;
/// then move around with one finger. [onZoomed] tells a pager to stay on this
/// photo meanwhile, and [onDismiss] is called by a swipe down at normal size
/// only, so that moving a zoomed photo never closes it.
class EdZoomable extends StatefulWidget {
  const EdZoomable({super.key, required this.child, this.onZoomed, this.onDismiss, this.onTap});
  final Widget child;
  final ValueChanged<bool>? onZoomed;
  final VoidCallback? onDismiss;
  final VoidCallback? onTap;

  static const maxScale = 5.0;
  static const doubleTapScale = 2.5;

  @override
  State<EdZoomable> createState() => _EdZoomableState();
}

class _EdZoomableState extends State<EdZoomable> with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final _motion = AnimationController(vsync: this, duration: EdMotion.medium);
  Animation<Matrix4>? _path;
  Offset _tapped = Offset.zero;
  final _fingers = <int>{};
  bool _zoomed = false;

  /// How far the photo follows a swipe down.
  double _drop = 0;

  @override
  void initState() {
    super.initState();
    _view.addListener(_follow);
    _motion.addListener(() {
      if (_path case final path?) _view.value = path.value;
    });
  }

  @override
  void dispose() {
    _motion.dispose();
    _view.dispose();
    super.dispose();
  }

  void _follow() => _tell();

  /// Two fingers count as zooming from the start: a pager must not take the
  /// movement for a swipe.
  void _tell() {
    final zoomed = _fingers.length > 1 || _view.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed == _zoomed) return;
    setState(() {
      _zoomed = zoomed;
      if (zoomed) _drop = 0;
    });
    widget.onZoomed?.call(zoomed);
  }

  void _doubleTap() {
    final Matrix4 to;
    if (_view.value.getMaxScaleOnAxis() > 1.01) {
      to = Matrix4.identity();
    } else {
      const by = EdZoomable.doubleTapScale;
      // The point that was tapped stays under the finger.
      to = Matrix4.identity()
        ..translateByDouble(-_tapped.dx * (by - 1), -_tapped.dy * (by - 1), 0, 1)
        ..scaleByDouble(by, by, 1, 1);
    }
    if (EdMotion.of(context, EdMotion.medium) == Duration.zero) {
      _view.value = to;
      return;
    }
    _path = Matrix4Tween(begin: _view.value, end: to).animate(CurvedAnimation(parent: _motion, curve: EdMotion.ease));
    _motion.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (e) {
          _motion.stop();
          _fingers.add(e.pointer);
          _tell();
        },
        onPointerUp: (e) => _lift(e.pointer),
        onPointerCancel: (e) => _lift(e.pointer),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onDoubleTapDown: (d) => _tapped = d.localPosition,
          onDoubleTap: _doubleTap,
          onVerticalDragUpdate: _zoomed || widget.onDismiss == null ? null : (d) => setState(() => _drop = (_drop + d.delta.dy).clamp(0, 400)),
          onVerticalDragEnd: _zoomed || widget.onDismiss == null
              ? null
              : (d) {
                  if (_drop > 110 || _drop > 30 && d.velocity.pixelsPerSecond.dy > 700) {
                    widget.onDismiss!();
                  } else {
                    setState(() => _drop = 0);
                  }
                },
          child: Transform.translate(
            offset: Offset(0, _drop),
            child: InteractiveViewer(
              transformationController: _view,
              minScale: 1,
              maxScale: EdZoomable.maxScale,
              // At normal size one finger turns the page or closes.
              panEnabled: _zoomed,
              child: widget.child,
            ),
          ),
        ),
      );

  void _lift(int pointer) {
    _fingers.remove(pointer);
    _tell();
  }
}

/// How many pixels wide a photo is decoded to be zoomed: sharp when enlarged,
/// without keeping the full size of the camera in memory.
int edZoomPixels(BuildContext context) =>
    (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 1.6).round().clamp(720, 2048);

/// Shows one photo over the page, entire and with its own proportions. Closes
/// with the cross, a tap beside it, a swipe down or Back.
Future<void> showEdPhoto(BuildContext context, ImageProvider image, {required String label, Widget? missing}) {
  final pixels = edZoomPixels(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.stringsNow.close,
    barrierColor: EdPalette.night.withValues(alpha: .94),
    transitionDuration: EdMotion.of(context, EdMotion.medium),
    transitionBuilder: (_, a, _, child) {
      final t = CurvedAnimation(parent: a, curve: EdMotion.ease);
      return FadeTransition(opacity: t, child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(t), child: child));
    },
    pageBuilder: (context, _, _) => SafeArea(
      child: Stack(children: [
        Positioned.fill(
          child: EdZoomable(
            onDismiss: () => Navigator.of(context).maybePop(),
            onTap: () => Navigator.of(context).maybePop(),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(EdSpace.md),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(EdRadius.image),
                  child: Image(
                    image: ResizeImage.resizeIfNeeded(pixels, null, image),
                    fit: BoxFit.contain,
                    semanticLabel: label,
                    frameBuilder: (_, child, frame, sync) => sync || frame != null
                        ? child
                        : const SizedBox.square(dimension: 220, child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: EdPalette.white))),
                    errorBuilder: (context, _, _) =>
                        missing ??
                        SizedBox.square(
                          dimension: 220,
                          child: Center(
                            child: Text(context.strings.photoNotLoaded, textAlign: TextAlign.center, style: context.ed.t.body.copyWith(color: EdPalette.white)),
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(top: 6, start: 10, child: EdBackButton(style: EdCircleStyle.glass, icon: AppIcons.close, onPressed: () => Navigator.of(context).maybePop())),
      ]),
    ),
  );
}

/// A profile picture that opens larger. Without a picture there is nothing to
/// open: the monogram is only drawn.
class EdAvatarButton extends StatelessWidget {
  const EdAvatarButton({super.key, required this.asset, required this.name, required this.child});
  final String asset;
  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (asset.isEmpty) return child;
    return Pressable(
      semanticLabel: context.strings.profilePhotoOf(name),
      onTap: () => showEdPhoto(
        context,
        asset.startsWith('http') ? NetworkImage(CloudinaryUrls.display(asset, width: 1440)) : AssetImage(asset),
        label: context.stringsNow.profilePhotoOf(name),
        missing: Avatar(asset: '', name: name, size: 220),
      ),
      child: child,
    );
  }
}
