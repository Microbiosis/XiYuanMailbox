/// XiYuanApp — Flutter MaterialApp 根组件
library;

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

class XiYuanApp extends StatelessWidget {
  const XiYuanApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();

    return MaterialApp(
      title: 'XiYuan Mailbox',
      debugShowCheckedModeBanner: false,
      themeMode: themeNotifier.mode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          primary: const Color(0xFF1A73E8),
          error: const Color(0xFFDC2626),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8AB4F8),
          primary: const Color(0xFF8AB4F8),
          error: const Color(0xFFF87171),
          brightness: Brightness.dark,
        ),
      ),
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
