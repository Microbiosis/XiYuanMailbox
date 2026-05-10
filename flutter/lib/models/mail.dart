/// 邮件数据模型
library;

class Mail {
  final String id;
  final String? messageId;
  final String from;
  final String to;
  final String? cc;
  final String subject;
  final String? body;
  final DateTime? date;
  final bool isRead;
  final bool isStarred;
  final List<String> tags;
  final List<Attachment> attachments;

  const Mail({
    required this.id,
    this.messageId,
    required this.from,
    required this.to,
    this.cc,
    required this.subject,
    this.body,
    this.date,
    this.isRead = false,
    this.isStarred = false,
    this.tags = const [],
    this.attachments = const [],
  });

  factory Mail.fromJson(Map<String, dynamic> json) {
    return Mail(
      id: json['id'] as String,
      messageId: json['message_id'] as String?,
      from: json['from'] as String,
      to: json['to'] as String,
      cc: json['cc'] as String?,
      subject: json['subject'] as String? ?? '(无主题)',
      body: json['body'] as String?,
      date: json['date'] != null
          ? DateTime.tryParse(json['date'] as String)
          : null,
      isRead: json['is_read'] as bool? ?? false,
      isStarred: json['is_starred'] as bool? ?? false,
      tags: (json['tags'] as List?)?.cast<String>() ?? [],
      attachments: (json['attachments'] as List?)
              ?.map((a) => Attachment.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'message_id': messageId,
        'from': from,
        'to': to,
        'cc': cc,
        'subject': subject,
        'body': body,
        'date': date?.toIso8601String(),
        'is_read': isRead,
        'is_starred': isStarred,
        'tags': tags,
        'attachments': attachments.map((a) => a.toJson()).toList(),
      };
}

class Attachment {
  final String filename;
  final String mimeType;
  final int size;
  final String? contentId;

  const Attachment({
    required this.filename,
    required this.mimeType,
    required this.size,
    this.contentId,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) {
    return Attachment(
      filename: json['filename'] as String,
      mimeType: json['mime_type'] as String? ?? 'application/octet-stream',
      size: json['size'] as int? ?? 0,
      contentId: json['content_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'filename': filename,
        'mime_type': mimeType,
        'size': size,
        'content_id': contentId,
      };
}
