import 'package:flutter_test/flutter_test.dart';
import 'package:xiyuan_mailbox/utils/html_sanitizer.dart';

void main() {
  group('sanitizeHtml', () {
    test('removes script blocks', () {
      final out = sanitizeHtml('<p>hi</p><script>alert(1)</script>');
      expect(out, isNot(contains('script')));
      expect(out, isNot(contains('alert')));
      expect(out, contains('<p>hi</p>'));
    });

    test('removes quoted on* handlers', () {
      final out = sanitizeHtml('<img src="x" onerror="alert(1)">');
      expect(out, isNot(contains('onerror')));
    });

    test('removes unquoted on* handlers', () {
      final out = sanitizeHtml('<img src=x onerror=alert(1)>');
      expect(out, isNot(contains('onerror')));
      expect(out, isNot(contains('alert')));
    });

    test('removes svg onload', () {
      final out = sanitizeHtml('<svg onload="alert(1)"></svg>');
      expect(out, isNot(contains('onload')));
    });

    test('neutralizes javascript: uri', () {
      final out = sanitizeHtml('<a href="javascript:alert(1)">x</a>');
      expect(out, isNot(contains('javascript:')));
    });

    test('neutralizes obfuscated javascript: uri', () {
      final out = sanitizeHtml('<a href="java\nscript:alert(1)">x</a>');
      expect(out.toLowerCase(), isNot(contains('script:')));
    });

    test('removes iframe and embed', () {
      final out = sanitizeHtml(
        '<iframe src="https://evil"></iframe><embed src="evil.swf">',
      );
      expect(out, isNot(contains('iframe')));
      expect(out, isNot(contains('embed')));
    });

    test('removes srcset', () {
      final out = sanitizeHtml('<img src="a.png" srcset="b.png 2x">');
      expect(out, isNot(contains('srcset')));
    });
  });

  group('isSafeUrl', () {
    test('allows http and https', () {
      expect(isSafeUrl('https://example.com'), isTrue);
      expect(isSafeUrl('http://example.com'), isTrue);
    });

    test('rejects other schemes', () {
      expect(isSafeUrl('javascript:alert(1)'), isFalse);
      expect(isSafeUrl('file:///etc/passwd'), isFalse);
      expect(isSafeUrl('data:text/html,x'), isFalse);
    });
  });
}
