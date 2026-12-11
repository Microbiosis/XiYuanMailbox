import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:xiyuan_mailbox/app.dart';
import 'package:xiyuan_mailbox/pages/settings.dart';
import 'package:xiyuan_mailbox/services/mail_service.dart';
import 'package:xiyuan_mailbox/services/sentinel_service.dart';
import 'package:xiyuan_mailbox/services/theme_notifier.dart';
import 'package:xiyuan_mailbox/services/locale_notifier.dart';

Widget _buildApp() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: MailService()),
      ChangeNotifierProvider.value(value: SentinelService()),
      ChangeNotifierProvider.value(value: ThemeNotifier()),
      ChangeNotifierProvider.value(value: LocaleNotifier(const Locale('zh', 'CN'))),
    ],
    child: const XiYuanApp(),
  );
}

void main() {
  testWidgets('App renders inbox title', (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp());
    // 收件箱加载有 200ms 防抖，推进时钟让定时器触发完毕
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('收件箱'), findsAtLeastNWidgets(1));
  });

  testWidgets('Settings page has title and sections',
      (WidgetTester tester) async {
    await tester.pumpWidget(_buildApp());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
    await tester.pump();
    await tester.pump();
    // 收件箱加载的 200ms 防抖定时器需要走完
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('设置'), findsAtLeastNWidgets(1));
    expect(find.text('深色模式'), findsOneWidget);
    expect(find.text('账户管理'), findsOneWidget);
    expect(find.byType(Switch), findsAtLeastNWidgets(1));
  });
}
