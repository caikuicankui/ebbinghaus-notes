import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 只让上一帧淡出。主题依赖只更新一次，所有已打开的页面都保留状态。
class ThemeTransition extends StatefulWidget {
  const ThemeTransition({
    super.key,
    required this.brightness,
    required this.reduced,
    required this.child,
  });

  final Brightness brightness;
  final bool reduced;
  final Widget child;

  @override
  State<ThemeTransition> createState() => _ThemeTransitionState();
}

class _ThemeTransitionState extends State<ThemeTransition>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _surface = GlobalKey();
  ui.Image? _previous;
  late final _fade =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 240),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });
  late final _opacity = ReverseAnimation(
    _fade.drive(CurveTween(curve: Curves.easeInOut)),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(ThemeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduced) {
      _release();
      return;
    }
    if (oldWidget.brightness == widget.brightness) return;
    final frame = _surface.currentContext?.findRenderObject();
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        frame is! RenderRepaintBoundary ||
        !frame.hasSize ||
        frame.size.isEmpty ||
        frame.debugNeedsPaint) {
      _release();
      return;
    }
    // 仅在内存中暂留一帧，限制高分屏的纹理大小。连续切换从当前混合画面继续。
    final ratio = math.min(
      MediaQuery.devicePixelRatioOf(context),
      math.sqrt(3 * 1024 * 1024 / (frame.size.width * frame.size.height)),
    );
    final image = frame.toImageSync(pixelRatio: ratio);
    _previous?.dispose();
    _previous = image;
    _fade.value = 0;
    // 新主题首帧可能需要重新排版。它绘制完后再计时，避免直接跳过淡出的前半段。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_previous, image)) _fade.forward();
    });
  }

  void _release() {
    if (_previous == null) return;
    _fade.stop();
    _previous!.dispose();
    _previous = null;
  }

  void _finish() {
    if (_previous != null) setState(_release);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _finish();
  }

  @override
  void didChangeMetrics() => _finish();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _previous?.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: _surface,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_previous != null)
          IgnorePointer(
            child: RawImage(
              image: _previous,
              opacity: _opacity,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.low,
            ),
          ),
      ],
    ),
  );
}
