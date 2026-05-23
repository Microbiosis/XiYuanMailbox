/// XiYuanApp — Flutter MaterialApp 根组件
/// 三层令牌架构: AppColors → SemanticTokens → ComponentTokens
library;

// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'pages/inbox.dart';
import 'pages/compose.dart';
import 'pages/settings.dart';
import 'pages/mail_detail.dart';
import 'pages/plugin_manager.dart';
import 'pages/contacts.dart';
import 'pages/account_config.dart';
import 'services/theme_notifier.dart';
import 'services/locale_notifier.dart';
import 'tokens/design_tokens.dart';
import 'i18n/app_localizations.dart';
import 'i18n/app_localizations_delegate.dart';

class XiYuanApp extends StatelessWidget {
  const XiYuanApp({super.key});

  /// 构建 ColorScheme — 从语义令牌派生
  static ColorScheme _buildColorScheme(Brightness brightness) {
    final sem = SemanticTokens.of(brightness);
    final isLight = brightness == Brightness.light;

    return ColorScheme(
      brightness: brightness,
      primary: sem.actionPrimary,
      onPrimary: sem.textOnPrimary,
      primaryContainer: isLight ? AppColors.primaryLight : AppColors.primary,
      onPrimaryContainer: sem.textOnPrimary,
      secondary: AppColors.secondary,
      onSecondary: sem.textOnPrimary,
      secondaryContainer: isLight
          ? AppColors.secondaryContainer
          : AppColors.darkSecondaryContainer,
      onSecondaryContainer: isLight
          ? AppColors.primary
          : AppColors.secondaryContainer,
      tertiary: AppColors.tertiary,
      onTertiary: sem.textPrimary,
      tertiaryContainer: isLight
          ? AppColors.tertiaryContainer
          : AppColors.darkTertiaryContainer,
      onTertiaryContainer: isLight
          ? AppColors.gray500
          : AppColors.tertiaryContainer,
      error: sem.statusError,
      onError: isLight ? AppColors.white : AppColors.black,
      surface: sem.surfaceDefault,
      onSurface: sem.textPrimary,
      surfaceContainerHighest: sem.surfaceContainer,
      onSurfaceVariant: sem.textSecondary,
      outline: sem.borderDefault,
      shadow: isLight ? AppColors.gray200 : AppColors.darkSurfaceElevated,
    );
  }

  /// 构建 ThemeData — 组件令牌驱动所有组件主题
  static ThemeData _buildTheme(Brightness brightness) {
    final comp = ComponentTokens.of(brightness);
    final sem = SemanticTokens.of(brightness);

    return ThemeData(
      useMaterial3: true,
      colorScheme: _buildColorScheme(brightness),
      brightness: brightness,

      // Scaffold
      scaffoldBackgroundColor: comp.scaffoldBg,

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: comp.appbarBg,
        foregroundColor: comp.appbarFg,
        elevation: comp.appbarElevation,
        scrolledUnderElevation: comp.appbarScrolledElevation,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: comp.appbarFg,
          fontSize: AppText.xl,
          fontWeight: FontWeight.w600,
        ),
      ),

      // Card
      cardTheme: CardThemeData(
        color: comp.cardBg,
        elevation: comp.cardElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(comp.cardBorderRadius),
          side: BorderSide(color: comp.cardBorder),
        ),
      ),

      // NavigationBar
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: comp.navBg,
        indicatorColor: comp.navIndicator,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: comp.navSelectedFg,
              fontSize: AppText.xs,
              fontWeight: FontWeight.w600,
            );
          }
          return TextStyle(
            color: comp.navUnselectedFg,
            fontSize: AppText.xs,
          );
        }),
      ),

      // FAB
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: comp.buttonFabBg,
        foregroundColor: comp.buttonFabFg,
        elevation: comp.buttonFabElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(comp.buttonBorderRadius),
        ),
      ),

      // Chip
      chipTheme: ChipThemeData(
        backgroundColor: comp.chipBg,
        selectedColor: comp.chipSelectedBg,
        labelStyle: TextStyle(
          color: sem.textPrimary,
          fontSize: AppText.sm,
        ),
        side: BorderSide(color: comp.chipBorder),
      ),

      // Input
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: comp.inputBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(comp.inputBorderRadius),
          borderSide: BorderSide(color: comp.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(comp.inputBorderRadius),
          borderSide: BorderSide(color: comp.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(comp.inputBorderRadius),
          borderSide: BorderSide(color: comp.inputFocusBorder, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(comp.inputBorderRadius),
          borderSide: BorderSide(color: comp.inputErrorBorder),
        ),
      ),

      // Divider
      dividerColor: comp.dividerColor,
    );
  }

  static ThemeData _lightTheme() => _buildTheme(Brightness.light);
  static ThemeData _darkTheme() => _buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();

    final localeNotifier = context.watch<LocaleNotifier>();

    return MaterialApp(
      title: '汐源邮箱',
      debugShowCheckedModeBanner: false,
      themeMode: themeNotifier.mode,
      theme: _lightTheme(),
      darkTheme: _darkTheme(),
      locale: localeNotifier.locale,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: supportedLocales,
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
