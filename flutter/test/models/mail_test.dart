import 'package:flutter_test/flutter_test.dart';
import 'package:xiyuan_mailbox/models/mail.dart';

void main() {
  group('Mail.fromJson', () {
    test('parses minimal mail', () {
      final json = {
        'id': '1',
        'from': 'a@b.com',
        'to': 'c@d.com',
        'subject': 'Hello',
      };

      final mail = Mail.fromJson(json);
      expect(mail.id, '1');
      expect(mail.from, 'a@b.com');
      expect(mail.to, 'c@d.com');
      expect(mail.subject, 'Hello');
      expect(mail.isRead, false);
      expect(mail.isStarred, false);
      expect(mail.tags, isEmpty);
      expect(mail.attachments, isEmpty);
    });

    test('parses full mail with all fields', () {
      final json = {
        'id': '2',
        'message_id': '<abc@mail.example.com>',
        'from': 'sender@example.com',
        'to': 'recipient@example.com',
        'cc': 'cc@example.com',
        'subject': 'Test Subject',
        'body': 'This is the body.',
        'date': '2026-05-12T10:30:00.000Z',
        'is_read': true,
        'is_starred': true,
        'tags': ['inbox', 'important'],
        'attachments': [
          {
            'filename': 'doc.pdf',
            'mime_type': 'application/pdf',
            'size': 1024,
          }
        ],
      };

      final mail = Mail.fromJson(json);
      expect(mail.id, '2');
      expect(mail.messageId, '<abc@mail.example.com>');
      expect(mail.cc, 'cc@example.com');
      expect(mail.body, 'This is the body.');
      expect(mail.date, isNotNull);
      expect(mail.date!.year, 2026);
      expect(mail.isRead, true);
      expect(mail.isStarred, true);
      expect(mail.tags, ['inbox', 'important']);
      expect(mail.attachments, hasLength(1));
      expect(mail.attachments.first.filename, 'doc.pdf');
    });

    test('handles null subject gracefully', () {
      final json = {
        'id': '3',
        'from': 'a@b.com',
        'to': 'c@d.com',
      };

      final mail = Mail.fromJson(json);
      expect(mail.subject, '(无主题)');
    });

    test('handles missing optional fields with defaults', () {
      final json = {
        'id': '4',
        'from': 'a@b.com',
        'to': 'c@d.com',
        'subject': 'Hi',
        'date': 'invalid-date-string',
      };

      final mail = Mail.fromJson(json);
      expect(mail.date, isNull); // invalid date → null
      expect(mail.cc, isNull);
      expect(mail.body, isNull);
      expect(mail.isRead, false);
      expect(mail.isStarred, false);
    });
  });

  group('Mail.toJson', () {
    test('round-trips through fromJson', () {
      final original = const Mail(
        id: '5',
        from: 'f@e.com',
        to: 'e@f.com',
        subject: 'Roundtrip',
        body: 'Body text',
        isRead: true,
        isStarred: true,
        tags: ['tag1'],
      );

      final json = original.toJson();
      final restored = Mail.fromJson(json);
      expect(restored.id, original.id);
      expect(restored.subject, original.subject);
      expect(restored.body, original.body);
      expect(restored.isRead, original.isRead);
      expect(restored.isStarred, original.isStarred);
      expect(restored.tags, original.tags);
    });
  });

  group('Attachment.fromJson', () {
    test('parses with defaults', () {
      final json = {
        'filename': 'file.txt',
      };

      final att = Attachment.fromJson(json);
      expect(att.filename, 'file.txt');
      expect(att.mimeType, 'application/octet-stream');
      expect(att.size, 0);
      expect(att.contentId, isNull);
    });

    test('parses full attachment', () {
      final json = {
        'filename': 'image.png',
        'mime_type': 'image/png',
        'size': 2048,
        'content_id': 'cid:img001',
      };

      final att = Attachment.fromJson(json);
      expect(att.filename, 'image.png');
      expect(att.mimeType, 'image/png');
      expect(att.size, 2048);
      expect(att.contentId, 'cid:img001');
    });
  });

  group('Attachment.toJson', () {
    test('round-trips', () {
      const att = Attachment(
        filename: 'file.pdf',
        mimeType: 'application/pdf',
        size: 4096,
      );

      final json = att.toJson();
      final restored = Attachment.fromJson(json);
      expect(restored.filename, att.filename);
      expect(restored.mimeType, att.mimeType);
      expect(restored.size, att.size);
    });
  });
}
