/// 响应式布局常用常量与工具方法。
///
/// 布局依据逻辑宽度以及屏幕短边尺寸判断，与设备型号无关，
/// 因此可以自适应 16:9、16:10、4:3 等任意屏幕比例。
class Responsive {
  /// 按 Material 规范，屏幕短边达到 600 逻辑像素时使用平板布局。
  static const double tabletBreakpoint = 600;

  /// 平板下内容整体最大宽度，避免横屏时内容横跨整屏
  static const double contentMaxWidth = 960;
}
