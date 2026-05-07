/// XiYuanApp — Flutter MaterialApp 根组件

import 'package:flutter/material.dart';
import 'pages/inbox.dart';
import 'pages/compose.dart';
import 'pages/settings.dart';

class XiYuanApp extends StatelessWidget {
  const XiYuanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XiYuan Mailbox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1A73E8),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF8AB4F8),
        brightness: Brightness.dark,
      ),
      home: const InboxPage(),
      routes: {
        '/compose': (_) => const ComposePage(),
        '/settings': (_) => const SettingsPage(),
      },
    );
  }
}
