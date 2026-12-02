import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../utils/responsive.dart';

/// Android 手机保持竖屏，平板遵循系统旋转设置。
class AdaptiveOrientation extends StatefulWidget {
  const AdaptiveOrientation({super.key, required this.child});

  final Widget child;

  @override
  State<AdaptiveOrientation> createState() => _AdaptiveOrientationState();
}

class _AdaptiveOrientationState extends State<AdaptiveOrientation>
    with WidgetsBindingObserver {
  ui.FlutterView? _view;
  bool? _portraitLocked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.maybeOf(context);
    _updateOrientation();
  }

  @override
  void didChangeMetrics() => _updateOrientation();

  void _updateOrientation() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final display = _view?.display;
    if (display == null ||
        display.size.isEmpty ||
        !display.size.isFinite ||
        display.devicePixelRatio <= 0 ||
        !display.devicePixelRatio.isFinite) {
      // 启动时先等待完整的尺寸信息，再决定是否锁定方向。
      // 显示屏信息就绪后，观察器会重新判断。
      return;
    }

    // 分屏或带黑边的应用窗口可能小于设备屏幕。
    // 使用整个显示屏的尺寸，避免对平板误用手机的方向锁定。
    final logicalDisplaySize = display.size / display.devicePixelRatio;
    final lockPortrait =
        logicalDisplaySize.shortestSide < Responsive.tabletBreakpoint;
    if (_portraitLocked == lockPortrait) return;
    _portraitLocked = lockPortrait;
    unawaited(
      SystemChrome.setPreferredOrientations(
        lockPortrait ? [DeviceOrientation.portraitUp] : [],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _view = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
