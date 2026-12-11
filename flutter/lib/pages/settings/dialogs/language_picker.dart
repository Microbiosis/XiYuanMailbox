/// 语言选择对话框
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../services/locale_notifier.dart';
import '../../../tokens/design_tokens.dart';

Future<void> showLanguagePicker(BuildContext context, LocaleNotifier notifier) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final current = notifier.locale;
      Widget option(String label, Locale locale) {
        final selected = current == locale;
        return ListTile(
          title: Text(label),
          leading: Icon(
            selected ? LucideIcons.checkCircle : LucideIcons.circle,
            color: selected ? AppColors.primary : null,
          ),
          onTap: () {
            notifier.setLocale(locale);
            Navigator.pop(ctx);
          },
        );
      }

      return SimpleDialog(
        title: const Text('选择语言'),
        children: [
          option('简体中文 (zh_CN)', const Locale('zh', 'CN')),
          option('English (en_US)', const Locale('en', 'US')),
        ],
      );
    },
  );
}
