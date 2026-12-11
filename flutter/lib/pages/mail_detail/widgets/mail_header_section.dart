/// 邮件头信息（发件人/收件人/抄送/时间）
library;

import 'package:flutter/material.dart';

import '../../../bridge/api/models.dart';
import '../../../tokens/design_tokens.dart';
import '../../../utils/formatters.dart';

class MailHeaderSection extends StatelessWidget {
  final MailInfo mail;

  const MailHeaderSection({super.key, required this.mail});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final compact = constraints.maxWidth < 400;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (compact) ...[
              _block('发件人', mail.from),
              _block('收件人', mail.to),
            ] else ...[
              _row('发件人', mail.from),
              _row('收件人', mail.to),
            ],
            if (mail.cc != null)
              compact ? _block('抄送', mail.cc!) : _row('抄送', mail.cc!),
            if (mail.date != null)
              compact
                  ? _block('时间', formatDateTime(mail.date!))
                  : _row('时间', formatDateTime(mail.date!)),
          ],
        );
      },
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.gray400, fontSize: 13),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  Widget _block(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.gray400, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}
