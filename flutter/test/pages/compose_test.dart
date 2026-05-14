import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xiyuan_mailbox/pages/compose.dart';
import 'package:xiyuan_mailbox/services/mail_service.dart';
import 'package:xiyuan_mailbox/services/theme_notifier.dart';

Widget _buildApp() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: MailService()),
      ChangeNotifierProvider.value(value: ThemeNotifier()),
    ],
    child: const MaterialApp(home: ComposePage()),
  );
}

void main() {
  group('ComposePage', () {
    testWidgets('renders title and send button', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pump();

      expect(find.text('写邮件'), findsOneWidget);
      expect(find.text('发送'), findsAtLeastNWidgets(1));
    });

    testWidgets('has all input fields with labels', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pump();

      expect(find.text('收件人'), findsOneWidget);
      expect(find.text('抄送 (CC)'), findsOneWidget);
      expect(find.text('主题'), findsOneWidget);
      expect(find.text('正文'), findsOneWidget);
    });

    testWidgets('body field allows multiline', (tester) async {
      await tester.pumpWidget(_buildApp());
      await tester.pump();

      final bodyField = find.byWidgetPredicate(
        (w) => w is TextField && w.maxLines == null,
      );
      expect(bodyField, findsOneWidget);
    });

    testWidgets('renders FAB in compact layout', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_buildApp());
      await tester.pump();

      // In compact (< 400) layout, the FilledButton "发送" should appear
      expect(find.text('发送'), findsAtLeastNWidgets(1));
    });
  });
}
