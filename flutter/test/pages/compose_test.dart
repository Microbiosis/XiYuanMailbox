import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xiyuan_mailbox/bridge/api/models.dart';
import 'package:xiyuan_mailbox/pages/compose.dart';
import 'package:xiyuan_mailbox/services/mail_service.dart';
import 'package:xiyuan_mailbox/services/sentinel_service.dart';
import 'package:xiyuan_mailbox/services/theme_notifier.dart';

Widget _buildApp({MailService? mailService}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: mailService ?? MailService()),
      ChangeNotifierProvider.value(value: SentinelService()),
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

    testWidgets('failed send keeps page open and surfaces error',
        (tester) async {
      final mailService = MailService();
      mailService.debugSetSendMailFn(({
        required String to,
        required String subject,
        required String body,
        String? cc,
        bool? encrypt,
      }) async {
        return const SendResult(
          success: false,
          message: 'SMTP 速率受限',
        );
      });

      await tester.pumpWidget(_buildApp(mailService: mailService));
      await tester.pump();

      // 填入收件人
      await tester.enterText(find.byType(TextField).first, 'foo@bar.com');
      await tester.pump();

      // 触发发送（点击 AppBar 中的 TextButton "发送"）
      await tester.tap(find.text('发送').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 页面未关闭，仍能找到 AppBar 标题
      expect(find.text('写邮件'), findsOneWidget);
      // 错误提示被展示
      expect(find.text('SMTP 速率受限'), findsOneWidget);
    });
  });
}
