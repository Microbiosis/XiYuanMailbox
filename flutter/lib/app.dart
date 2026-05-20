/// XiYuanApp — Flutter MaterialApp 根组件
/// Ant Design 规范 + 汐源邮箱色板
library;

// ignore_for_file: prefer_const_constructors
// ColorScheme/ThemeData 引用 design_tokens 抽象类, 无法 const

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'pages/inbox.dart';
import 'pages/compose.dart';
import 'pages/settings.dart';
import 'pages/mail_detail.dart';
import 'pages/plugin_manager.dart';
import 'pages/contacts.dart';
import 'pages/account_config.dart';
import 'services/theme_notifier.dart';
import 'tokens/design_tokens.dart';

class XiYuanApp extends StatelessWidget {
  const XiYuanApp({super.key});

  // ── Ant Design 浅色主题 ──
  static ThemeData _lightTheme() {
    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.primaryLight,
      onPrimaryContainer: AppColors.white,
      secondary: AppColors.secondary,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.secondaryContainer,
      onSecondaryContainer: AppColors.onSecondaryContainer,
      tertiary: AppColors.tertiary,
      onTertiary: AppColors.gray900,
      tertiaryContainer: AppColors.tertiaryContainer,
      onTertiaryContainer: AppColors.onTertiaryContainer,
      error: AppColors.error,
      onError: AppColors.white,
      surface: AppColors.surface,
      onSurface: AppColors.gray900,
      surfaceContainerHighest: AppColors.surfaceContainer,
      onSurfaceVariant: AppColors.gray500,
      outline: AppColors.gray400,
      shadow: AppColors.gray200,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.primary,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: AppColors.primary,
          fontSize: AppText.xl,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.gray200),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.primaryBg,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: AppColors.primary,
              fontSize: AppText.xs,
              fontWeight: FontWeight.w600,
            );
          }
          return TextStyle(
            color: AppColors.gray500,
            fontSize: AppText.xs,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceContainer,
        selectedColor: AppColors.primaryBg,
        labelStyle: TextStyle(color: AppColors.gray900, fontSize: AppText.sm),
        side: BorderSide.none,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.gray200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.gray200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }

  // ── Ant Design 深色主题 ──
  static ThemeData _darkTheme() {
    final scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.primaryLight,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.primary,
      onPrimaryContainer: AppColors.white,
      secondary: AppColors.secondary,
      onSecondary: AppColors.white,
      secondaryContainer: Color(0xFF3D3D7F),
      onSecondaryContainer: Color(0xFFBFBFF7),
      tertiary: AppColors.tertiary,
      onTertiary: AppColors.gray900,
      tertiaryContainer: Color(0xFF5C3A52),
      onTertiaryContainer: Color(0xFFF4CBF2),
      error: Color(0xFFF87171),
      onError: AppColors.black,
      surface: Color(0xFF1A1A2E),
      onSurface: Color(0xFFE5E5E5),
      surfaceContainerHighest: Color(0xFF2A2A3E),
      onSurfaceVariant: Color(0xFFA1A1A1),
      outline: Color(0xFF71717A),
      shadow: Color(0xFF3A3A4E),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF1A1A2E),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF1A1A2E),
        foregroundColor: AppColors.primaryLight,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF2A2A3E),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF2A2A3E),
        indicatorColor: AppColors.primary.withAlpha(40),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryLight,
        foregroundColor: AppColors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();

    return MaterialApp(
      title: '汐源邮箱',
      debugShowCheckedModeBanner: false,
      themeMode: themeNotifier.mode,
      theme: _lightTheme(),
      darkTheme: _darkTheme(),
      home: const InboxPage(),
      routes: {
        '/compose': (_) => const ComposePage(),
        '/settings': (_) => const SettingsPage(),
        '/detail': (_) => const MailDetailPage(),
        '/plugins': (_) => const PluginManagerPage(),
        '/contacts': (_) => const ContactsPage(),
        '/account': (_) => const AccountConfigPage(),
      },
    );
  }
}
