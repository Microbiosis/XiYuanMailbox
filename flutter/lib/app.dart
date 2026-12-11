/// XiYuanApp — Flutter MaterialApp 根组件
/// 三层令牌架构: AppColors → SemanticTokens → ComponentTokens
library;

// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'pages/inbox.dart';
import 'pages/compose.dart';
import 'pages/settings.dart';
import 'pages/mail_detail.dart';
import 'pages/plugins/plugin_manager_page.dart';
import 'pages/contacts.dart';
import 'pages/account_config.dart';
import 'pages/e2ee_keys.dart';
import 'services/theme_notifier.dart';
import 'services/locale_notifier.dart';
import 'tokens/design_tokens.dart';
import 'utils/breakpoints.dart';
import 'i18n/app_localizations.dart';
import 'i18n/app_localizations_delegate.dart';
import 'widgets/sentinel_banner.dart';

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
      primaryContainer:
          isLight ? AppColors.primaryLighter : AppColors.primaryLight,
      onPrimaryContainer: sem.textOnPrimary,
      secondary: AppColors.tertiary,
      onSecondary: sem.textOnPrimary,
      secondaryContainer:
          isLight ? AppColors.secondary : AppColors.darkSecondaryContainer,
      onSecondaryContainer:
          isLight ? AppColors.white : AppColors.primaryLighter,
      tertiary: AppColors.accent,
      onTertiary: sem.textPrimary,
      tertiaryContainer:
          isLight ? AppColors.primaryLighter : AppColors.darkTertiaryContainer,
      onTertiaryContainer:
          isLight ? AppColors.gray500 : AppColors.primaryLighter,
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
          return TextStyle(color: comp.navUnselectedFg, fontSize: AppText.xs);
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
        labelStyle: TextStyle(color: sem.textPrimary, fontSize: AppText.sm),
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
      home: const _AppShell(),
      routes: {
        '/compose': (_) => const ComposePage(),
        '/detail': (_) => const MailDetailPage(),
        '/account': (_) => const AccountConfigPage(),
        '/e2ee': (_) => const E2EEKeysPage(),
        '/plugins': (_) => const PluginManagerPage(),
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// _AppShell — 响应式导航壳
// 桌面端: NavigationRail 侧边栏
// 移动端: BottomNavigationBar 底部导航
// ═══════════════════════════════════════════════════════════════

class _AppShell extends StatefulWidget {
  const _AppShell();

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _selectedIndex = 0;

  static const _destinations = [
    NavigationDestination(icon: Icon(LucideIcons.inbox), label: '收件箱'),
    NavigationDestination(icon: Icon(LucideIcons.users), label: '联系人'),
    NavigationDestination(icon: Icon(LucideIcons.puzzle), label: '插件'),
    NavigationDestination(icon: Icon(LucideIcons.settings), label: '设置'),
  ];

  static const _railDestinations = [
    NavigationRailDestination(
      icon: Icon(LucideIcons.inbox),
      label: Text('收件箱'),
    ),
    NavigationRailDestination(
      icon: Icon(LucideIcons.users),
      label: Text('联系人'),
    ),
    NavigationRailDestination(
      icon: Icon(LucideIcons.puzzle),
      label: Text('插件'),
    ),
    NavigationRailDestination(
      icon: Icon(LucideIcons.settings),
      label: Text('设置'),
    ),
  ];

  Widget _buildPage(int index) {
    final page = switch (index) {
      0 => const InboxPage(),
      1 => const ContactsPage(),
      2 => const PluginManagerPage(),
      3 => const SettingsPage(),
      _ => const InboxPage(),
    };
    return Column(
      children: [
        const SentinelBanner(),
        Expanded(child: page),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Breakpoints.isMobile(context);

    if (isMobile) {
      // 移动端: 底部导航栏
      return Scaffold(
        body: _buildPage(_selectedIndex),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (i) => setState(() => _selectedIndex = i),
          destinations: _destinations,
        ),
        floatingActionButton:
            _selectedIndex == 0
                ? FloatingActionButton(
                  onPressed: () => Navigator.pushNamed(context, '/compose'),
                  tooltip: '写邮件',
                  child: const Icon(LucideIcons.pencil),
                )
                : null,
      );
    }

    // 桌面端/平板端: NavigationRail 侧边栏
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            labelType: NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FloatingActionButton(
                onPressed: () => Navigator.pushNamed(context, '/compose'),
                tooltip: '写邮件',
                mini: true,
                child: const Icon(LucideIcons.pencil),
              ),
            ),
            destinations: _railDestinations,
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _buildPage(_selectedIndex)),
        ],
      ),
    );
  }
}
