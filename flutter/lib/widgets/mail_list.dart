/// 邮件列表组件

import 'package:flutter/material.dart';
import '../models/mail.dart';

class MailList extends StatelessWidget {
  final List<Mail> mails;
  final VoidCallback onRefresh;

  const MailList({super.key, required this.mails, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    if (mails.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(child: Text('收件箱为空', style: TextStyle(color: Colors.grey, fontSize: 16))),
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
  final Mail mail;
  const _MailTile(this.mail);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: mail.isRead ? Colors.grey.shade200 : Colors.blue.shade50,
        child: Text(mail.from.isNotEmpty ? mail.from[0].toUpperCase() : '?',
            style: TextStyle(fontWeight: FontWeight.bold, color: mail.isRead ? Colors.grey : Colors.blue)),
      ),
      title: Text(mail.subject,
          style: TextStyle(fontWeight: mail.isRead ? FontWeight.normal : FontWeight.bold),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(mail.from, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(_formatDate(mail.date), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      onTap: () => _showDetail(context),
    );
  }

  void _showDetail(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(mail.subject),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('发件人: ${mail.from}'),
            Text('收件人: ${mail.to}'),
            const Divider(),
            Text(mail.body ?? '(无正文)'),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭'))],
      ),
    );
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.month}/${dt.day}';
  }
}
