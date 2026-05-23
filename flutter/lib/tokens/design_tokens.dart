/// XiYuan Mailbox Design Tokens — 三层令牌架构
///
/// 原始层 (AppColors)     → 单一色值来源，只定义 hex，不定义用途
/// 语义层 (SemanticTokens) → 用途别名，区分 light/dark
/// 组件层 (ComponentTokens) → 组件专用，引用语义令牌
///
/// 配色方案: Ant Design 规范 + 汐源邮箱色板
///   主色    #003da0 深蓝
///   辅色    #216add 亮蓝
///   表面    #eeeaff 浅紫
///   容器    #def0f8 浅蓝
///   强调    #c28dff 紫色
library;

import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════
// Layer 1 — 原始令牌 (Primitive Tokens)
// 唯一允许出现 hex 字面量的层。不表达语义，不表达组件用途。
// ═══════════════════════════════════════════════════════════════

abstract class AppColors {
  AppColors._();

  // ── Primary ──
  static const primary = Color(0xFF003DA0);
  static const primaryLight = Color(0xFF216ADD);
  static const primaryBg = Color(0xFFE8F0FE);

  // ── Secondary ──
  static const secondary = Color(0xFF216ADD);
  static const secondaryContainer = Color(0xFFBFBFF7);

  // ── Tertiary ──
  static const tertiary = Color(0xFFF1B2D6);
  static const tertiaryContainer = Color(0xFFF4CBF2);

  // ── Surface ──
  static const surface = Color(0xFFEEEAFF);
  static const surfaceContainer = Color(0xFFDEF0F8);

  // ── Accent ──
  static const accent = Color(0xFFC28DFF);

  // ── 功能色 ──
  static const error = Color(0xFFDC2626);
  static const success = Color(0xFF4DB6AC);
  static const warning = Color(0xFFF59E0B);

  // ── Neutral ──
  static const gray50 = Color(0xFFFAFAFA);
  static const gray100 = Color(0xFFF5F5F5);
  static const gray200 = Color(0xFFE5E5E5);
  static const gray400 = Color(0xFFA1A1A1);
  static const gray500 = Color(0xFF71717A);
  static const gray900 = Color(0xFF18181B);
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);

  // ── Dark mode extra ──
  static const darkSurface = Color(0xFF1A1A2E);
  static const darkSurfaceElevated = Color(0xFF2A2A3E);
  static const darkError = Color(0xFFF87171);
  static const darkTertiaryContainer = Color(0xFF5C3A52);
  static const darkSecondaryContainer = Color(0xFF3D3D7F);
}

// ═══════════════════════════════════════════════════════════════
// Layer 2 — 语义令牌 (Semantic Tokens)
// 按用途命名: surface/文字/边框/操作/状态/交互。
// light + dark 双实例，引用原始令牌。
// ═══════════════════════════════════════════════════════════════

class SemanticTokens {
  // ── Surface 表面 ──
  final Color surfaceDefault;
  final Color surfaceElevated;
  final Color surfaceDim;
  final Color surfaceContainer;

  // ── Text 文字 ──
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color textOnPrimary;

  // ── Border 边框 ──
  final Color borderDefault;
  final Color borderFocus;
  final Color borderError;

  // ── Action 操作 ──
  final Color actionPrimary;
  final Color actionHover;
  final Color actionPressed;
  final Color actionDisabledBg;
  final Color actionDisabledFg;

  // ── Status 状态 ──
  final Color statusSuccess;
  final Color statusWarning;
  final Color statusError;
  final Color statusSuccessBg;
  final Color statusWarningBg;
  final Color statusErrorBg;

  // ── Interactive 交互反馈 ──
  final Color interactiveHover;
  final Color interactivePressed;

  const SemanticTokens({
    required this.surfaceDefault,
    required this.surfaceElevated,
    required this.surfaceDim,
    required this.surfaceContainer,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.textOnPrimary,
    required this.borderDefault,
    required this.borderFocus,
    required this.borderError,
    required this.actionPrimary,
    required this.actionHover,
    required this.actionPressed,
    required this.actionDisabledBg,
    required this.actionDisabledFg,
    required this.statusSuccess,
    required this.statusWarning,
    required this.statusError,
    required this.statusSuccessBg,
    required this.statusWarningBg,
    required this.statusErrorBg,
    required this.interactiveHover,
    required this.interactivePressed,
  });

  // ── Light ──
  static const light = SemanticTokens(
    surfaceDefault: AppColors.surface,
    surfaceElevated: AppColors.white,
    surfaceDim: AppColors.gray50,
    surfaceContainer: AppColors.surfaceContainer,
    textPrimary: AppColors.gray900,
    textSecondary: AppColors.gray500,
    textDisabled: AppColors.gray400,
    textOnPrimary: AppColors.white,
    borderDefault: AppColors.gray200,
    borderFocus: AppColors.primary,
    borderError: AppColors.error,
    actionPrimary: AppColors.primary,
    actionHover: AppColors.primaryLight,
    actionPressed: AppColors.primary,
    actionDisabledBg: AppColors.gray200,
    actionDisabledFg: AppColors.gray400,
    statusSuccess: AppColors.success,
    statusWarning: AppColors.warning,
    statusError: AppColors.error,
    statusSuccessBg: Color(0xFFE8F5F4),
    statusWarningBg: Color(0xFFFEF3E0),
    statusErrorBg: Color(0xFFFEE9E9),
    interactiveHover: Color(0x14003DA0),
    interactivePressed: Color(0x1E003DA0),
  );

  // ── Dark ──
  static const dark = SemanticTokens(
    surfaceDefault: AppColors.darkSurface,
    surfaceElevated: AppColors.darkSurfaceElevated,
    surfaceDim: AppColors.black,
    surfaceContainer: AppColors.darkSurfaceElevated,
    textPrimary: Color(0xFFE5E5E5),
    textSecondary: Color(0xFFA1A1A1),
    textDisabled: Color(0xFF71717A),
    textOnPrimary: AppColors.white,
    borderDefault: Color(0xFF71717A),
    borderFocus: AppColors.primaryLight,
    borderError: AppColors.darkError,
    actionPrimary: AppColors.primaryLight,
    actionHover: AppColors.primary,
    actionPressed: AppColors.primaryLight,
    actionDisabledBg: Color(0xFF3A3A4E),
    actionDisabledFg: Color(0xFF71717A),
    statusSuccess: Color(0xFF4DB6AC),
    statusWarning: Color(0xFFF59E0B),
    statusError: AppColors.darkError,
    statusSuccessBg: Color(0xFF1A3A36),
    statusWarningBg: Color(0xFF3A3020),
    statusErrorBg: Color(0xFF3A2020),
    interactiveHover: Color(0x14216ADD),
    interactivePressed: Color(0x1E216ADD),
  );

  /// 按亮度取对应语义令牌集
  static SemanticTokens of(Brightness b) =>
      b == Brightness.light ? light : dark;
}

// ═══════════════════════════════════════════════════════════════
// Layer 3 — 组件令牌 (Component Tokens)
// 组件专用，引用语义令牌。light + dark 双实例。
// ═══════════════════════════════════════════════════════════════

class ComponentTokens {
  // ── Button - Primary (FilledButton) ──
  final Color buttonPrimaryBg;
  final Color buttonPrimaryFg;
  final Color buttonPrimaryHoverBg;
  final Color buttonPrimaryPressedBg;
  final Color buttonPrimaryDisabledBg;
  final Color buttonPrimaryDisabledFg;
  final double buttonBorderRadius;

  // ── Button - Outline (OutlinedButton) ──
  final Color buttonOutlineBorder;
  final Color buttonOutlineFg;
  final Color buttonOutlineHoverFg;

  // ── Button - Text (TextButton) ──
  final Color buttonTextFg;

  // ── Button - Icon (IconButton) ──
  final Color buttonIconFg;
  final Color buttonIconHoverBg;

  // ── Button - FAB ──
  final Color buttonFabBg;
  final Color buttonFabFg;
  final double buttonFabElevation;

  // ── Input (TextField) ──
  final Color inputBg;
  final Color inputBorder;
  final Color inputFocusBorder;
  final Color inputErrorBorder;
  final Color inputText;
  final Color inputPlaceholder;
  final Color inputLabel;
  final double inputBorderRadius;

  // ── Card ──
  final Color cardBg;
  final Color cardBorder;
  final double cardBorderRadius;
  final double cardElevation;

  // ── Chip ──
  final Color chipBg;
  final Color chipSelectedBg;
  final Color chipSelectedFg;
  final Color chipBorder;
  final double chipBorderRadius;

  // ── Dialog ──
  final Color dialogBg;
  final Color dialogBarrier;
  final double dialogBorderRadius;

  // ── Tab ──
  final Color tabIndicator;
  final Color tabSelectedFg;
  final Color tabUnselectedFg;

  // ── AppBar ──
  final Color appbarBg;
  final Color appbarFg;
  final double appbarElevation;
  final double appbarScrolledElevation;

  // ── NavigationBar ──
  final Color navBg;
  final Color navIndicator;
  final Color navSelectedFg;
  final Color navUnselectedFg;

  // ── Scaffold ──
  final Color scaffoldBg;

  // ── Divider ──
  final Color dividerColor;

  // ── Loading ──
  final Color loadingIndicator;

  // ── SnackBar ──
  final Color snackbarSuccessBg;
  final Color snackbarErrorBg;
  final Color snackbarWarningBg;
  final Color snackbarInfoBg;
  final Color snackbarFg;

  const ComponentTokens({
    required this.buttonPrimaryBg,
    required this.buttonPrimaryFg,
    required this.buttonPrimaryHoverBg,
    required this.buttonPrimaryPressedBg,
    required this.buttonPrimaryDisabledBg,
    required this.buttonPrimaryDisabledFg,
    required this.buttonBorderRadius,
    required this.buttonOutlineBorder,
    required this.buttonOutlineFg,
    required this.buttonOutlineHoverFg,
    required this.buttonTextFg,
    required this.buttonIconFg,
    required this.buttonIconHoverBg,
    required this.buttonFabBg,
    required this.buttonFabFg,
    required this.buttonFabElevation,
    required this.inputBg,
    required this.inputBorder,
    required this.inputFocusBorder,
    required this.inputErrorBorder,
    required this.inputText,
    required this.inputPlaceholder,
    required this.inputLabel,
    required this.inputBorderRadius,
    required this.cardBg,
    required this.cardBorder,
    required this.cardBorderRadius,
    required this.cardElevation,
    required this.chipBg,
    required this.chipSelectedBg,
    required this.chipSelectedFg,
    required this.chipBorder,
    required this.chipBorderRadius,
    required this.dialogBg,
    required this.dialogBarrier,
    required this.dialogBorderRadius,
    required this.tabIndicator,
    required this.tabSelectedFg,
    required this.tabUnselectedFg,
    required this.appbarBg,
    required this.appbarFg,
    required this.appbarElevation,
    required this.appbarScrolledElevation,
    required this.navBg,
    required this.navIndicator,
    required this.navSelectedFg,
    required this.navUnselectedFg,
    required this.scaffoldBg,
    required this.dividerColor,
    required this.loadingIndicator,
    required this.snackbarSuccessBg,
    required this.snackbarErrorBg,
    required this.snackbarWarningBg,
    required this.snackbarInfoBg,
    required this.snackbarFg,
  });

  // ── Light ──
  static final light = ComponentTokens(
    // Button - Primary
    buttonPrimaryBg: SemanticTokens.light.actionPrimary,
    buttonPrimaryFg: SemanticTokens.light.textOnPrimary,
    buttonPrimaryHoverBg: SemanticTokens.light.actionHover,
    buttonPrimaryPressedBg: SemanticTokens.light.actionPressed,
    buttonPrimaryDisabledBg: SemanticTokens.light.actionDisabledBg,
    buttonPrimaryDisabledFg: SemanticTokens.light.actionDisabledFg,
    buttonBorderRadius: 12,
    // Button - Outline
    buttonOutlineBorder: SemanticTokens.light.borderDefault,
    buttonOutlineFg: SemanticTokens.light.actionPrimary,
    buttonOutlineHoverFg: SemanticTokens.light.actionHover,
    // Button - Text
    buttonTextFg: SemanticTokens.light.actionPrimary,
    // Button - Icon
    buttonIconFg: SemanticTokens.light.textSecondary,
    buttonIconHoverBg: SemanticTokens.light.surfaceContainer,
    // Button - FAB
    buttonFabBg: SemanticTokens.light.actionPrimary,
    buttonFabFg: SemanticTokens.light.textOnPrimary,
    buttonFabElevation: 2,
    // Input
    inputBg: SemanticTokens.light.surfaceDefault,
    inputBorder: SemanticTokens.light.borderDefault,
    inputFocusBorder: SemanticTokens.light.borderFocus,
    inputErrorBorder: SemanticTokens.light.borderError,
    inputText: SemanticTokens.light.textPrimary,
    inputPlaceholder: SemanticTokens.light.textSecondary,
    inputLabel: SemanticTokens.light.textSecondary,
    inputBorderRadius: 6,
    // Card
    cardBg: SemanticTokens.light.surfaceElevated,
    cardBorder: SemanticTokens.light.borderDefault,
    cardBorderRadius: 8,
    cardElevation: 0,
    // Chip
    chipBg: AppColors.surfaceContainer,
    chipSelectedBg: AppColors.primaryBg,
    chipSelectedFg: SemanticTokens.light.actionPrimary,
    chipBorder: AppColors.gray200,
    chipBorderRadius: 16,
    // Dialog
    dialogBg: SemanticTokens.light.surfaceElevated,
    dialogBarrier: const Color(0x80000000),
    dialogBorderRadius: 16,
    // Tab
    tabIndicator: SemanticTokens.light.actionPrimary,
    tabSelectedFg: SemanticTokens.light.actionPrimary,
    tabUnselectedFg: SemanticTokens.light.textSecondary,
    // AppBar
    appbarBg: SemanticTokens.light.surfaceElevated,
    appbarFg: SemanticTokens.light.actionPrimary,
    appbarElevation: 0,
    appbarScrolledElevation: 1,
    // NavigationBar
    navBg: SemanticTokens.light.surfaceElevated,
    navIndicator: AppColors.primaryBg,
    navSelectedFg: SemanticTokens.light.actionPrimary,
    navUnselectedFg: SemanticTokens.light.textSecondary,
    // Scaffold
    scaffoldBg: SemanticTokens.light.surfaceDefault,
    // Divider
    dividerColor: SemanticTokens.light.borderDefault,
    // Loading
    loadingIndicator: SemanticTokens.light.actionPrimary,
    // SnackBar
    snackbarSuccessBg: SemanticTokens.light.statusSuccess,
    snackbarErrorBg: SemanticTokens.light.statusError,
    snackbarWarningBg: SemanticTokens.light.statusWarning,
    snackbarInfoBg: SemanticTokens.light.actionPrimary,
    snackbarFg: SemanticTokens.light.textOnPrimary,
  );

  // ── Dark ──
  static final dark = ComponentTokens(
    // Button - Primary
    buttonPrimaryBg: SemanticTokens.dark.actionPrimary,
    buttonPrimaryFg: SemanticTokens.dark.textOnPrimary,
    buttonPrimaryHoverBg: SemanticTokens.dark.actionHover,
    buttonPrimaryPressedBg: SemanticTokens.dark.actionPressed,
    buttonPrimaryDisabledBg: SemanticTokens.dark.actionDisabledBg,
    buttonPrimaryDisabledFg: SemanticTokens.dark.actionDisabledFg,
    buttonBorderRadius: 12,
    // Button - Outline
    buttonOutlineBorder: SemanticTokens.dark.borderDefault,
    buttonOutlineFg: SemanticTokens.dark.actionPrimary,
    buttonOutlineHoverFg: SemanticTokens.dark.actionHover,
    // Button - Text
    buttonTextFg: SemanticTokens.dark.actionPrimary,
    // Button - Icon
    buttonIconFg: SemanticTokens.dark.textSecondary,
    buttonIconHoverBg: SemanticTokens.dark.surfaceContainer,
    // Button - FAB
    buttonFabBg: SemanticTokens.dark.actionPrimary,
    buttonFabFg: SemanticTokens.dark.textOnPrimary,
    buttonFabElevation: 2,
    // Input
    inputBg: SemanticTokens.dark.surfaceElevated,
    inputBorder: SemanticTokens.dark.borderDefault,
    inputFocusBorder: SemanticTokens.dark.borderFocus,
    inputErrorBorder: SemanticTokens.dark.borderError,
    inputText: SemanticTokens.dark.textPrimary,
    inputPlaceholder: SemanticTokens.dark.textSecondary,
    inputLabel: SemanticTokens.dark.textSecondary,
    inputBorderRadius: 6,
    // Card
    cardBg: SemanticTokens.dark.surfaceElevated,
    cardBorder: Colors.transparent,
    cardBorderRadius: 8,
    cardElevation: 0,
    // Chip
    chipBg: AppColors.darkSurfaceElevated,
    chipSelectedBg: AppColors.primary.withAlpha(40),
    chipSelectedFg: SemanticTokens.dark.actionPrimary,
    chipBorder: AppColors.darkSurfaceElevated,
    chipBorderRadius: 16,
    // Dialog
    dialogBg: SemanticTokens.dark.surfaceElevated,
    dialogBarrier: const Color(0xB0000000),
    dialogBorderRadius: 16,
    // Tab
    tabIndicator: SemanticTokens.dark.actionPrimary,
    tabSelectedFg: SemanticTokens.dark.actionPrimary,
    tabUnselectedFg: SemanticTokens.dark.textSecondary,
    // AppBar
    appbarBg: SemanticTokens.dark.surfaceDefault,
    appbarFg: SemanticTokens.dark.actionPrimary,
    appbarElevation: 0,
    appbarScrolledElevation: 1,
    // NavigationBar
    navBg: SemanticTokens.dark.surfaceElevated,
    navIndicator: AppColors.primary.withAlpha(40),
    navSelectedFg: SemanticTokens.dark.actionPrimary,
    navUnselectedFg: SemanticTokens.dark.textSecondary,
    // Scaffold
    scaffoldBg: SemanticTokens.dark.surfaceDefault,
    // Divider
    dividerColor: SemanticTokens.dark.borderDefault,
    // Loading
    loadingIndicator: SemanticTokens.dark.actionPrimary,
    // SnackBar
    snackbarSuccessBg: SemanticTokens.dark.statusSuccess,
    snackbarErrorBg: SemanticTokens.dark.statusError,
    snackbarWarningBg: SemanticTokens.dark.statusWarning,
    snackbarInfoBg: SemanticTokens.dark.actionPrimary,
    snackbarFg: SemanticTokens.dark.textOnPrimary,
  );

  /// 按亮度取对应组件令牌集
  static ComponentTokens of(Brightness b) =>
      b == Brightness.light ? light : dark;
}

// ═══════════════════════════════════════════════════════════════
// 兼容性保留 — 旧版 API 转发
// ═══════════════════════════════════════════════════════════════

/// @deprecated 使用 [SemanticTokens] 替代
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

// ── Spacing (4px base) ──
abstract class AppSpacing {
  AppSpacing._();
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
  AppRadius._();
  static const double sm = 4;
  static const double md = 6;
  static const double lg = 8;
  static const double xl = 12;
  static const double xxl = 16;
}

// ── Typography Scale ──
abstract class AppText {
  AppText._();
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
  AppBreakpoints._();
  static const double mobile = 600;
  static const double tablet = 900;
}
