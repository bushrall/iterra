import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// The logo animation of the launch (assets/splash, made for Iterra), over
/// the app while its first screen is prepared underneath.
///
/// The app never waits for it to load. The logo draws itself in two
/// seconds, stays until [ready], then leaves while the first screen appears.
/// The still logo takes its place when motion is reduced on the phone, or if
/// the animation cannot be read.
class LaunchAnimation extends StatefulWidget {
  const LaunchAnimation({super.key, required this.ready, required this.child, this.assets});

  /// The first screen is there.
  final ValueNotifier<bool> ready;
  final Widget child;

  /// Where the files are read from; null in the app.
  final AssetBundle? assets;

  @override
  State<LaunchAnimation> createState() => _LaunchAnimationState();
}

class _LaunchAnimationState extends State<LaunchAnimation> with TickerProviderStateMixin {
  // Frames of the file: drawn at 120 (2.0 s), gone at 135 (2.25 s).
  static const _frames = 136;
  static const _drawn = 120;
  static const _gone = 135;

  /// The drawing is wider than the logo inside it.
  static const _drawingToLogo = 1292 / 1091.56;

  late final _logo = AnimationController(vsync: this);
  late final _curtain = AnimationController(vsync: this, value: 1);
  late final bool _dark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
  late final bool _still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  LottieComposition? _composition;
  bool _failed = false;
  bool _held = false;
  bool _leaving = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    widget.ready.addListener(_tryLeave);
    unawaited(_still ? _hold() : _play());
  }

  Future<void> _play() async {
    try {
      final composition = await AssetLottie('assets/splash/iterra_splash_${_dark ? 'dark' : 'light'}.json', bundle: widget.assets).load();
      if (!mounted) return;
      setState(() => _composition = composition);
      // From the first frame that is really on the screen.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await _logo.animateTo(_drawn / _frames, duration: const Duration(seconds: 2)).orCancel;
    } on TickerCanceled {
      return;
    } catch (e) {
      debugPrint('Iterra: launch animation not readable ($e)');
      if (!mounted) return;
      setState(() => _failed = true);
    }
    await _hold();
  }

  Future<void> _hold() async {
    _held = true;
    await _tryLeave();
  }

  Future<void> _tryLeave() async {
    if (!widget.ready.value || !_held || _leaving) return;
    _leaving = true;
    // The first screen must have been drawn once under the curtain.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final animated = _composition != null && !_failed;
    final time = Duration(milliseconds: animated ? 250 : 150);
    setState(() {});
    if (animated) unawaited(_logo.animateTo(_gone / _frames, duration: time));
    try {
      await _curtain.animateTo(0, duration: time).orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) setState(() => _done = true);
  }

  @override
  void dispose() {
    widget.ready.removeListener(_tryLeave);
    _logo.dispose();
    _curtain.dispose();
    super.dispose();
  }

  Widget _drawing(double width) {
    final composition = _composition;
    if (composition != null && !_failed) {
      return Lottie(composition: composition, controller: _logo, width: width * _drawingToLogo, frameRate: FrameRate.max);
    }
    if (!_still && !_failed) return const SizedBox.shrink();
    return SvgPicture.asset('assets/splash/iterra_final_${_dark ? 'dark' : 'light'}.svg', bundle: widget.assets, width: width);
  }

  @override
  Widget build(BuildContext context) {
    // The colours of the window Android shows before the first frame, see
    // `launch_background` in android/app/src/main/res.
    final ground = _dark ? const Color(0xFF0D0D0D) : const Color(0xFFF3F2EF);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(fit: StackFit.expand, children: [
        KeyedSubtree(key: const ValueKey('app'), child: widget.child),
        if (!_done)
          IgnorePointer(
            ignoring: _leaving,
            child: ExcludeSemantics(
              child: LayoutBuilder(builder: (context, box) {
                final width = (box.maxWidth * .56).clamp(0.0, 360.0);
                return Stack(key: const ValueKey('launch-animation'), fit: StackFit.expand, children: [
                  FadeTransition(opacity: _curtain, child: ColoredBox(color: ground)),
                  Center(
                    child: _composition != null && !_failed
                        ? _drawing(width)
                        : FadeTransition(opacity: _curtain, child: _drawing(width)),
                  ),
                ]);
              }),
            ),
          ),
      ]),
    );
  }
}
