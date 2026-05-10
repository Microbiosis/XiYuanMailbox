import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:xiyuan_mailbox/app.dart';
import 'package:xiyuan_mailbox/services/mail_service.dart';
import 'package:xiyuan_mailbox/services/theme_notifier.dart';

void main() {
  testWidgets('App renders inbox title', (WidgetTester tester) async {
    final mailService = MailService();
    final themeNotifier = ThemeNotifier();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: mailService),
          ChangeNotifierProvider.value(value: themeNotifier),
        ],
        child: const XiYuanApp(),
      ),
    );

    await tester.pump();
    expect(find.text('收件箱'), findsOneWidget);
  });
}
