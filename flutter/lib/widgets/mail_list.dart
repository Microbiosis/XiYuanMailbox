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
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
              child: Text('收件箱为空',
                  style: TextStyle(color: Colors.grey, fontSize: 16))),
        ],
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
    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            mail.isRead ? Colors.grey.shade200 : Colors.blue.shade50,
        child: Text(mail.from.isNotEmpty ? mail.from[0].toUpperCase() : '?',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: mail.isRead ? Colors.grey : Colors.blue)),
      ),
      title: Text(mail.subject,
          style: TextStyle(
              fontWeight: mail.isRead ? FontWeight.normal : FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle:
          Text(mail.from, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mail.isStarred)
            const Icon(Icons.star, color: Colors.amber, size: 16),
          const SizedBox(width: 4),
          if (mail.attachments.isNotEmpty)
            const Icon(Icons.attachment, color: Colors.grey, size: 16),
          const SizedBox(width: 8),
          Text(_formatDate(mail.date),
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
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
