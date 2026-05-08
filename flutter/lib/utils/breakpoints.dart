/// 响应式断点工具
library;

import 'package:flutter/material.dart';

/// 屏幕尺寸分类
enum ScreenSize { mobile, tablet, desktop }

/// 响应式断点
class Breakpoints {
  static const double mobileMax = 600;
  static const double tabletMax = 900;

  /// 从 BuildContext 获取当前屏幕类别
  static ScreenSize of(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < mobileMax) return ScreenSize.mobile;
    if (width < tabletMax) return ScreenSize.tablet;
    return ScreenSize.desktop;
  }

  static bool isMobile(BuildContext context) =>
      of(context) == ScreenSize.mobile;

  static bool isDesktop(BuildContext context) =>
      of(context) == ScreenSize.desktop;

  /// 水平内边距（根据屏幕大小自适应）
  static double horizontalPadding(BuildContext context) {
    switch (of(context)) {
      case ScreenSize.mobile:
        return 8;
      case ScreenSize.tablet:
        return 24;
      case ScreenSize.desktop:
        return 48;
    }
  }
}
