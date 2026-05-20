/// XiYuan Mailbox Design Tokens — Ant Design 规范
///
/// 配色:
///   #003da0  深蓝   Primary
///   #216add  亮蓝   Secondary
///   #eeeaff  浅紫   Surface
///   #def0f8  浅蓝   Surface Container
///   #F1B2D6  粉红   Tertiary
///   #f4cbf2  浅粉   Tertiary Container
///   #bfbff7  淡紫   Secondary Container
///   #c28dff  紫色   Accent
library;

import 'package:flutter/material.dart';

// ── Ant Design Primitive Colors ──
abstract class AppColors {
  // Primary 系列
  static const primary = Color(0xFF003DA0);
  static const primaryLight = Color(0xFF216ADD);
  static const primaryBg = Color(0xFFE8F0FE);

  // Secondary 系列
  static const secondary = Color(0xFF216ADD);
  static const secondaryContainer = Color(0xFFBFBFF7);
  static const onSecondaryContainer = Color(0xFF003DA0);

  // Tertiary 系列
  static const tertiary = Color(0xFFF1B2D6);
  static const tertiaryContainer = Color(0xFFF4CBF2);
  static const onTertiaryContainer = Color(0xFF6B3A5E);

  // Surface 系列
  static const surface = Color(0xFFEEEAFF);
  static const surfaceContainer = Color(0xFFDEF0F8);
  static const surfaceBright = Color(0xFFFFFFFF);
  static const surfaceDim = Color(0xFFD8D4F0);

  // Accent
  static const accent = Color(0xFFC28DFF);

  // 功能色
  static const error = Color(0xFFDC2626);
  static const success = Color(0xFF4DB6AC);
  static const warning = Color(0xFFF59E0B);

  // Neutral
  static const gray50 = Color(0xFFFAFAFA);
  static const gray100 = Color(0xFFF5F5F5);
  static const gray200 = Color(0xFFE5E5E5);
  static const gray400 = Color(0xFFA1A1A1);
  static const gray500 = Color(0xFF71717A);
  static const gray900 = Color(0xFF18181B);
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
}

// ── Semantic Colors ──
abstract class AppSemanticColors {
  static Color primary(BuildContext context) =>
      Theme.of(context).colorScheme.primary;
  static Color primaryContainer(BuildContext context) =>
      Theme.of(context).colorScheme.primaryContainer;
  static Color onPrimary(BuildContext context) =>
      Theme.of(context).colorScheme.onPrimary;
  static Color secondary(BuildContext context) =>
      Theme.of(context).colorScheme.secondary;
  static Color secondaryContainer(BuildContext context) =>
      Theme.of(context).colorScheme.secondaryContainer;
  static Color tertiary(BuildContext context) =>
      Theme.of(context).colorScheme.tertiary;
  static Color error(BuildContext context) =>
      Theme.of(context).colorScheme.error;
  static Color surface(BuildContext context) =>
      Theme.of(context).colorScheme.surface;
  static Color surfaceVariant(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerHighest;
  static Color onSurface(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;
  static Color outline(BuildContext context) =>
      Theme.of(context).colorScheme.outline;
}

// ── Spacing (4px base, Ant Design grid) ──
abstract class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

// ── Radius (Ant Design 规范: 6px default, 8px card) ──
abstract class AppRadius {
  static const double sm = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double xl = 12;
  static const double xxl = 16;
}

// ── Typography Scale (Ant Design 规范) ──
abstract class AppText {
  static const double xs = 12;
  static const double sm = 14;
  static const double base = 16;
  static const double lg = 18;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 30;
}

// ── Breakpoints ──
abstract class AppBreakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
}
