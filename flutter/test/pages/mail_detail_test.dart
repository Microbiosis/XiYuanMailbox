import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:xiyuan_mailbox/bridge/api/models.dart';
import 'package:xiyuan_mailbox/pages/mail_detail.dart';
import 'package:xiyuan_mailbox/services/mail_service.dart';
import 'package:xiyuan_mailbox/services/sentinel_service.dart';
import 'package:xiyuan_mailbox/services/theme_notifier.dart';

Future<void> _navigateToDetail(WidgetTester tester, MailInfo mail) async {
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: MailService()),
      ChangeNotifierProvider.value(value: SentinelService()),
      ChangeNotifierProvider.value(value: ThemeNotifier()),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () => Navigator.pushNamed(context, '/detail', arguments: mail),
          child: const Text('Go'),
        ),
      ),
      routes: {
        '/detail': (_) => const MailDetailPage(),
      },
    ),
  ));
  await tester.tap(find.text('Go'));
  await tester.pump();
  await tester.pump();
}

const MailInfo _testMail = MailInfo(
      id: 'test-id-001',
      messageId: '<msg@example.com>',
      from: 'sender@example.com',
      to: 'recipient@example.com',
      cc: 'cc@example.com',
      subject: 'Test Subject Line',
      body: 'This is the body of the email.',
      date: '2026-05-14T10:30:00.000Z',
      isRead: false,
      isStarred: true,
      tags: ['inbox'],
      attachments: [
        AttachmentInfo(
          filename: 'doc.pdf',
          mimeType: 'application/pdf',
          size: 1024,
        ),
      ],
      isEncrypted: false,
      isSigned: false,
    );

void main() {
  group('MailDetailPage', () {
    testWidgets('renders subject and sender', (tester) async {
      await _navigateToDetail(tester, _testMail);

      expect(find.text('Test Subject Line'), findsOneWidget);
      expect(find.text('sender@example.com'), findsOneWidget);
    });

    testWidgets('shows star icon for starred mail', (tester) async {
      await _navigateToDetail(tester, _testMail);

      expect(find.byIcon(LucideIcons.star), findsOneWidget);
    });

    testWidgets('shows attachment chip when attachments present', (tester) async {
      await _navigateToDetail(tester, _testMail);

      expect(find.text('doc.pdf'), findsOneWidget);
    });

    testWidgets('shows no attachment chip when no attachments', (tester) async {
      const mail = MailInfo(
        id: 'test-id-002',
        from: 'a@b.com',
        to: 'c@d.com',
        subject: 'No Attachments',
        body: 'Body text.',
        date: '2026-05-14',
        isRead: true,
        isStarred: false,
        tags: [],
        attachments: [],
        isEncrypted: false,
        isSigned: false,
      );
      await _navigateToDetail(tester, mail);

      expect(find.byIcon(Icons.attach_file), findsNothing);
    });
  });
}
