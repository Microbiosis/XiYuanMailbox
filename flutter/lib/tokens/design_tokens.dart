/// XiYuan Mailbox Design Tokens
///
/// Source of truth for colors, spacing, typography, and radius.
/// Mirrors assets/design-tokens.json and assets/design-tokens.css.
library;

import 'package:flutter/material.dart';

// ── Primitive Colors ──
abstract class AppColors {
  static const blue50 = Color(0xFFE8F0FE);
  static const blue500 = Color(0xFF1A73E8);
  static const blue600 = Color(0xFF1557B0);
  static const teal400 = Color(0xFF4DB6AC);
  static const red400 = Color(0xFFF87171);
  static const red500 = Color(0xFFDC2626);
  static const coral400 = Color(0xFFFF8E8E);
  static const coral500 = Color(0xFFFF6B6B);
  static const gray50 = Color(0xFFFAFAFA);
  static const gray100 = Color(0xFFF5F5F5);
  static const gray200 = Color(0xFFE5E5E5);
  static const gray400 = Color(0xFFA1A1A1);
  static const gray500 = Color(0xFF71717A);
  static const gray900 = Color(0xFF18181B);
  static const white = Color(0xFFFFFFFF);
}

// ── Semantic Colors ──
abstract class AppSemanticColors {
  static Color primary(BuildContext context) =>
      Theme.of(context).colorScheme.primary;
  static Color primaryContainer(BuildContext context) =>
      Theme.of(context).colorScheme.primaryContainer;
  static Color onPrimary(BuildContext context) =>
      Theme.of(context).colorScheme.onPrimary;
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
  static Color tertiary(BuildContext context) =>
      Theme.of(context).colorScheme.tertiary;
}

// ── Spacing (4px base) ──
abstract class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

// ── Radius ──
abstract class AppRadius {
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 12;
  static const double xl = 24;
}

// ── Typography Scale ──
abstract class AppText {
  static const double xs = 11;
  static const double sm = 13;
  static const double base = 15;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 30;
}

// ── Breakpoints ──
abstract class AppBreakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
}
