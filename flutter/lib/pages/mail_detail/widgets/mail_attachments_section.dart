/// 附件列表
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../bridge/api/models.dart';
import '../../../utils/formatters.dart';

class MailAttachmentsSection extends StatelessWidget {
  final List<AttachmentInfo> attachments;

  /// 正在下载的文件名；null 表示空闲
  final String? downloading;
  final ValueChanged<AttachmentInfo> onDownload;

  const MailAttachmentsSection({
    super.key,
    required this.attachments,
    required this.downloading,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '附件',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 4),
        ...attachments.map(
          (a) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.paperclip),
            title: Text(a.filename),
            subtitle: Text('${a.mimeType} · ${formatSize(a.size)}'),
            trailing:
                downloading == a.filename
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(LucideIcons.download, size: 18),
            onTap: downloading == null ? () => onDownload(a) : null,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
