/// 邮件列表组件
library;

import 'package:flutter/material.dart';
import '../bridge/api.dart';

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
                child: Text('收件箱为空',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                        fontSize: 16)),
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
        child: Text(mail.from.isNotEmpty ? mail.from[0].toUpperCase() : '?',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isRead ? cs.outline : cs.primary)),
      ),
      title: Text(mail.subject,
          style: TextStyle(
              fontWeight: isRead ? FontWeight.normal : FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(mail.from, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mail.isStarred)
            Icon(Icons.star, color: cs.tertiary, size: 16),
          const SizedBox(width: 4),
          if (mail.attachments.isNotEmpty)
            Icon(Icons.attachment, color: cs.outline, size: 16),
          const SizedBox(width: 8),
          Text(_formatDate(mail.date),
              style: TextStyle(fontSize: 12, color: cs.outline)),
        ],
      ),
      onTap: () {
        Navigator.pushNamed(context, '/detail', arguments: mail);
      },
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.month}/${dt.day}';
  }
}
