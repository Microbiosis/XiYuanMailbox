/// 邮件详情页 — 替代 AlertDialog，展示完整邮件信息
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../bridge/api.dart';
import '../services/mail_service.dart';
import '../utils/breakpoints.dart';

class MailDetailPage extends StatefulWidget {
  const MailDetailPage({super.key});

  @override
  State<MailDetailPage> createState() => _MailDetailPageState();
}

class _MailDetailPageState extends State<MailDetailPage> {
  bool _toggling = false;

  @override
  Widget build(BuildContext context) {
    final mail = ModalRoute.of(context)!.settings.arguments as MailInfo;
    final mailService = context.read<MailService>();

    return Scaffold(
      appBar: AppBar(
        title: Text(mail.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: mail.isStarred
                ? const Icon(Icons.star, color: Colors.amber)
                : const Icon(Icons.star_border),
            onPressed: _toggling
                ? null
                : () async {
                    setState(() => _toggling = true);
                    try {
                      await mailService.toggleStar(mail.id);
                    } finally {
                      if (mounted) setState(() => _toggling = false);
                    }
                  },
            tooltip: mail.isStarred ? '取消星标' : '添加星标',
          ),
          IconButton(
            icon: mail.isRead
                ? const Icon(Icons.markunread)
                : const Icon(Icons.drafts),
            onPressed: _toggling
                ? null
                : () async {
                    setState(() => _toggling = true);
                    try {
                      await mailService.toggleRead(mail.id);
                    } finally {
                      if (mounted) setState(() => _toggling = false);
                    }
                  },
            tooltip: mail.isRead ? '标记未读' : '标记已读',
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          final compact = constraints.maxWidth < 400;
          final hPadding = Breakpoints.horizontalPadding(context);
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 发件人 / 收件人（紧凑模式下纵向堆叠）
                if (compact) ...[
                  _infoBlock('发件人', mail.from),
                  _infoBlock('收件人', mail.to),
                ] else ...[
                  _infoRow('发件人', mail.from),
                  _infoRow('收件人', mail.to),
                ],
                if (mail.cc != null)
                  compact
                      ? _infoBlock('抄送', mail.cc!)
                      : _infoRow('抄送', mail.cc!),
                if (mail.date != null)
                  compact
                      ? _infoBlock('时间', _formatDateTime(mail.date!))
                      : _infoRow('时间', _formatDateTime(mail.date!)),
                const SizedBox(height: 8),

                // 标签
                if (mail.tags.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    children: mail.tags
                        .map((t) => Chip(
                              label:
                                  Text(t, style: const TextStyle(fontSize: 12)),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                ],

                // 附件
                if (mail.attachments.isNotEmpty) ...[
                  const Text('附件',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  ...mail.attachments.map((a) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.attachment),
                        title: Text(a.filename),
                        subtitle:
                            Text('${a.mimeType} · ${_formatSize(a.size)}'),
                      )),
                  const SizedBox(height: 8),
                ],

                const Divider(),

                // 正文
                SelectableText(
                  mail.body ?? '(无正文)',
                  style: const TextStyle(fontSize: 14, height: 1.6),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 56,
              child: Text(label,
                  style: const TextStyle(color: Colors.grey, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  Widget _infoBlock(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  String _formatDateTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _formatSize(BigInt bytes) {
    final b = bytes.toInt();
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
