import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xiyuan_mailbox/services/theme_notifier.dart';

void main() {
  group('ThemeNotifier', () {
    late ThemeNotifier notifier;

    setUp(() {
      notifier = ThemeNotifier();
    });

    test('default mode is system', () {
      expect(notifier.mode, ThemeMode.system);
      expect(notifier.isDark, false);
    });

    test('toggle from system → dark', () {
      notifier.setMode(ThemeMode.light);
      notifier.toggle();
      expect(notifier.mode, ThemeMode.dark);
      expect(notifier.isDark, true);
    });

    test('toggle from dark → light', () {
      notifier.setMode(ThemeMode.dark);
      notifier.toggle();
      expect(notifier.mode, ThemeMode.light);
      expect(notifier.isDark, false);
    });

    test('setMode changes mode', () {
      notifier.setMode(ThemeMode.dark);
      expect(notifier.mode, ThemeMode.dark);
      expect(notifier.isDark, true);

      notifier.setMode(ThemeMode.light);
      expect(notifier.mode, ThemeMode.light);
      expect(notifier.isDark, false);
    });

    test('notifyListeners is called on toggle', () {
      var notified = false;
      notifier.addListener(() => notified = true);

      notifier.toggle();
      expect(notified, true);
    });

    test('notifyListeners is called on setMode', () {
      var notified = false;
      notifier.addListener(() => notified = true);

      notifier.setMode(ThemeMode.dark);
      expect(notified, true);
    });
  });
}
