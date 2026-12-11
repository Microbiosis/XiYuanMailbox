/// 邮件列表组件
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../bridge/api/models.dart';

class MailList extends StatelessWidget {
  final List<MailInfo> mails;
  final VoidCallback onRefresh;

  const MailList({super.key, required this.mails, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    if (mails.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async => onRefresh(),
        child: ListView(
          children: [
            SizedBox(
              height: 200,
              child: Center(
                child: Text(
                  '收件箱为空',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView.builder(
        itemCount: mails.length,
        itemBuilder: (ctx, i) => _MailTile(mails[i]),
      ),
    );
  }
}

class _MailTile extends StatelessWidget {
  final MailInfo mail;
  const _MailTile(this.mail);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isRead = mail.isRead;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            isRead ? cs.surfaceContainerHighest : cs.primaryContainer,
        child: Text(
          mail.from.isNotEmpty ? mail.from[0].toUpperCase() : '?',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isRead ? cs.outline : cs.primary,
          ),
        ),
      ),
      title: Text(
        mail.subject,
        style: TextStyle(
          fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(mail.from, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mail.isStarred)
            Icon(LucideIcons.star, color: cs.tertiary, size: 16),
          const SizedBox(width: 4),
          if (mail.attachments.isNotEmpty)
            Icon(LucideIcons.paperclip, color: cs.outline, size: 16),
          const SizedBox(width: 8),
          Text(
            _formatDisplayDate(mail.date),
            style: TextStyle(fontSize: 12, color: cs.outline),
          ),
        ],
      ),
      onTap: () {
        Navigator.pushNamed(context, '/detail', arguments: mail);
      },
    );
  }

  static String _formatDisplayDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    // 只解析前 10 字符 (yyyy-mm-dd) 或前 16 字符 (yyyy-mm-ddThh:mm)
    final len = dateStr.length;
    if (len < 10) return '';
    final year = int.tryParse(dateStr.substring(0, 4));
    final month = int.tryParse(dateStr.substring(5, 7));
    final day = int.tryParse(dateStr.substring(8, 10));
    if (year == null || month == null || day == null) return '';
    final hour = len >= 13 ? int.tryParse(dateStr.substring(11, 13)) : 0;
    final minute = len >= 16 ? int.tryParse(dateStr.substring(14, 16)) : 0;
    final now = DateTime.now();
    if (year == now.year && month == now.month && day == now.day) {
      return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    }
    return '$month/$day';
  }
}
