/// 邮件详情页 — 完整邮件查看 + 操作
library;

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../bridge/api.dart';
import '../services/mail_service.dart';
import '../services/ai_service.dart';
import '../tokens/design_tokens.dart';
import '../utils/breakpoints.dart';

/// 净化异常消息（移除内部路径、网络地址等敏感信息）
String _safeError(Object e) {
  final msg = e.toString();
  // 移除文件路径
  var safe = msg.replaceAll(RegExp(r'[A-Z]:\\[^\s]*'), '');
  safe = safe.replaceAll(RegExp(r'/[^\s]*\.(rs|dart|toml|db)'), '');
  // 移除 IP:端口
  safe = safe.replaceAll(
    RegExp(r'\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}(:\d+)?'),
    '***',
  );
  // 截断过长消息
  if (safe.length > 120) safe = '${safe.substring(0, 120)}...';
  return safe.trim();
}

/// 净化 HTML 邮件内容（移除脚本、iframe、事件属性等危险元素）
String _sanitizeHtml(String html) {
  var s = html;
  // 移除 <script> / <style> / <iframe> / <object> / <embed> 及其内容
  s = s.replaceAll(
    RegExp(
      r'<\s*(script|style|iframe|object|embed)[^>]*>.*?<\s*/\s*\1\s*>',
      caseSensitive: false,
      dotAll: true,
    ),
    '',
  );
  s = s.replaceAll(
    RegExp(
      r'<\s*(script|style|iframe|object|embed)[^>]*/\s*>',
      caseSensitive: false,
    ),
    '',
  );
  // 移除 on* 事件属性
  s = s.replaceAll(RegExp(r'\s+on\w+\s*=\s*"[^"]*"', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r"\s+on\w+\s*=\s*'[^']*'", caseSensitive: false), '');
  // 移除 javascript: URI
  s = s.replaceAll(RegExp(r'javascript\s*:', caseSensitive: false), 'void:');
  return s;
}

class MailDetailPage extends StatefulWidget {
  const MailDetailPage({super.key});

  @override
  State<MailDetailPage> createState() => _MailDetailPageState();
}

class _MailDetailPageState extends State<MailDetailPage> {
  bool _toggling = false;
  bool _deleting = false;
  MailInfo? _fullMail;
  bool _loadingBody = false;
  String? _downloading; // 正在下载的附件文件名
  String? _aiResult;
  bool _aiLoading = false;
  String? _aiAction;
  List<PluginActionInfo> _pluginActions = [];
  String? _pluginActionLoading; // 正在执行的插件功能键 ID

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchFullMail();
      _loadPluginActions();
    });
  }

  Future<void> _loadPluginActions() async {
    try {
      final actions = await apiPluginActions(location: 'mail_detail');
      if (mounted) setState(() => _pluginActions = actions);
    } catch (_) {
      // 插件系统未初始化时静默忽略
    }
  }

  Future<void> _fetchFullMail() async {
    final mail = ModalRoute.of(context)!.settings.arguments as MailInfo;
    if (mail.body != null && mail.body!.isNotEmpty) return;
    setState(() => _loadingBody = true);
    try {
      _fullMail = apiStorageFetchMail(mailId: mail.id);
    } catch (_) {
      _fullMail = mail;
    } finally {
      if (mounted) setState(() => _loadingBody = false);
    }
  }

  Future<void> _downloadAttachment(AttachmentInfo att, String mailId) async {
    setState(() => _downloading = att.filename);
    try {
      final response = await apiDownloadAttachment(
        mailId: mailId,
        filename: att.filename,
      );
      // 解析 JSON 响应
      final json = jsonDecode(utf8.decode(response)) as Map<String, dynamic>;
      final base64 = json['content_base64'] as String? ?? '';
      final bytes = base64Decode(base64);

      // 保存到下载目录
      final dir = await getApplicationDocumentsDirectory();
      final downloadDir = Directory('${dir.path}/attachments');
      if (!await downloadDir.exists()) {
        await downloadDir.create(recursive: true);
      }
      // 安全清洗附件文件名（防止路径遍历）
      final safeName = att.filename
          .replaceAll(RegExp(r'[/\\]'), '_')
          .replaceAll('..', '_')
          .replaceAll(RegExp(r'[\x00-\x1f]'), '');
      final file = File('${downloadDir.path}/$safeName');
      await file.writeAsBytes(bytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已保存: ${att.filename} (${_formatSize(att.size)})'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('下载失败，请重试')));
      }
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final routeMail = ModalRoute.of(context)!.settings.arguments as MailInfo;
    final mail = _fullMail ?? routeMail;
    final mailService = context.read<MailService>();

    Future<void> doDelete() async {
      final navigator = Navigator.of(context);
      final confirm = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('删除邮件'),
              content: Text('确定要删除 "${mail.subject}" 吗？'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text(
                    '删除',
                    style: TextStyle(color: AppColors.error),
                  ),
                ),
              ],
            ),
      );
      if (confirm != true || !mounted) return;
      setState(() => _deleting = true);
      try {
        await mailService.delete(mail.id);
        if (mounted) navigator.pop();
      } finally {
        if (mounted) setState(() => _deleting = false);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(mail.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon:
                mail.isStarred
                    ? const Icon(LucideIcons.star, color: AppColors.warning)
                    : const Icon(LucideIcons.star),
            onPressed:
                _toggling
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
            icon:
                mail.isRead
                    ? const Icon(LucideIcons.mail)
                    : const Icon(LucideIcons.mailOpen),
            onPressed:
                _toggling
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
          IconButton(
            icon:
                _deleting
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.error,
                      ),
                    )
                    : const Icon(LucideIcons.trash2, color: AppColors.error),
            onPressed: _deleting || _toggling ? null : doDelete,
            tooltip: '删除',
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
                if (mail.tags.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    children:
                        mail.tags
                            .map(
                              (t) => Chip(
                                label: Text(
                                  t,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                              ),
                            )
                            .toList(),
                  ),
                  const SizedBox(height: 8),
                ],
                if (mail.attachments.isNotEmpty) ...[
                  const Text(
                    '附件',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  ...mail.attachments.map(
                    (a) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(LucideIcons.paperclip),
                      title: Text(a.filename),
                      subtitle: Text('${a.mimeType} · ${_formatSize(a.size)}'),
                      trailing:
                          _downloading == a.filename
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Icon(LucideIcons.download, size: 18),
                      onTap:
                          _downloading == null
                              ? () => _downloadAttachment(a, mail.id)
                              : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const Divider(),
                if (_loadingBody)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (mail.bodyHtml != null && mail.bodyHtml!.isNotEmpty)
                  HtmlWidget(
                    _sanitizeHtml(mail.bodyHtml!),
                    textStyle: const TextStyle(fontSize: 14, height: 1.6),
                    onErrorBuilder:
                        (context, element, error) => SelectableText(
                          mail.bodyText ?? mail.body ?? '(渲染失败)',
                          style: const TextStyle(fontSize: 14, height: 1.6),
                        ),
                  )
                else
                  SelectableText(
                    mail.bodyText ?? mail.body ?? '(无正文)',
                    style: const TextStyle(fontSize: 14, height: 1.6),
                  ),
                // AI 结果展示区
                if (_aiLoading) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 12),
                          Text('AI 正在$_aiAction...'),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_aiResult != null && !_aiLoading) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.sparkles,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'AI $_aiAction',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(LucideIcons.copy, size: 16),
                                onPressed: () {
                                  // Clipboard.setData(ClipboardData(text: _aiResult!));
                                },
                                tooltip: '复制',
                              ),
                              IconButton(
                                icon: const Icon(LucideIcons.x, size: 16),
                                onPressed:
                                    () => setState(() {
                                      _aiResult = null;
                                      _aiAction = null;
                                    }),
                                tooltip: '关闭',
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            _aiResult!,
                            style: const TextStyle(fontSize: 14, height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Divider(),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ActionButton(
                  icon: LucideIcons.reply,
                  label: '回复',
                  onTap:
                      () => Navigator.pushNamed(
                        context,
                        '/compose',
                        arguments: {
                          'to': mail.from,
                          'subject': 'Re: ${mail.subject}',
                        },
                      ),
                ),
                const SizedBox(width: 8),
                _ActionButton(
                  icon: LucideIcons.replyAll,
                  label: '全部回复',
                  onTap:
                      () => Navigator.pushNamed(
                        context,
                        '/compose',
                        arguments: {
                          'to': mail.from,
                          'cc': mail.cc,
                          'subject': 'Re: ${mail.subject}',
                        },
                      ),
                ),
                const SizedBox(width: 8),
                _ActionButton(
                  icon: LucideIcons.forward,
                  label: '转发',
                  onTap:
                      () => Navigator.pushNamed(
                        context,
                        '/compose',
                        arguments: {
                          'subject': 'Fwd: ${mail.subject}',
                          'body':
                              '\n\n---------- 转发邮件 ----------\n'
                              '发件人: ${mail.from}\n'
                              '时间: ${mail.date ?? ""}\n\n'
                              '${mail.bodyText ?? mail.body ?? ""}',
                        },
                      ),
                ),
                const SizedBox(width: 8),
                _ActionButton(
                  icon: LucideIcons.sparkles,
                  label: '摘要',
                  onTap: _aiLoading ? () {} : () => _aiSummarize(mail),
                ),
                const SizedBox(width: 8),
                _ActionButton(
                  icon: LucideIcons.languages,
                  label: '翻译',
                  onTap: _aiLoading ? () {} : () => _aiTranslate(mail),
                ),
                // 插件功能键（从已加载插件的 [[actions]] 动态渲染）
                ..._pluginActions.map(
                  (action) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _ActionButton(
                      icon: _pluginIcon(action.icon),
                      label: action.label,
                      onTap:
                          _pluginActionLoading != null
                              ? () {}
                              : () => _callPluginAction(action, mail),
                      loading:
                          _pluginActionLoading ==
                          '${action.pluginId}:${action.actionId}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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

  Widget _infoBlock(String label, String value) {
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

  String _formatDateTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _aiSummarize(MailInfo mail) async {
    setState(() {
      _aiLoading = true;
      _aiAction = '摘要';
      _aiResult = null;
    });
    try {
      final text =
          '${mail.from}: ${mail.subject}\n\n${mail.bodyText ?? mail.body ?? ""}';
      final result = await AiService.summarize(text);
      if (mounted) {
        setState(() {
          _aiResult = result;
          _aiLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aiLoading = false;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('AI 摘要失败，请重试')));
      }
    }
  }

  Future<void> _aiTranslate(MailInfo mail) async {
    setState(() {
      _aiLoading = true;
      _aiAction = '翻译';
      _aiResult = null;
    });
    try {
      final text = mail.bodyText ?? mail.body ?? mail.subject;
      final result = await AiService.translate(text);
      if (mounted) {
        setState(() {
          _aiResult = result;
          _aiLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aiLoading = false;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('AI 翻译失败，请重试')));
      }
    }
  }

  Future<void> _callPluginAction(PluginActionInfo action, MailInfo mail) async {
    // 需要确认的操作
    if (action.confirm) {
      final ok = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(action.label),
              content: Text(
                '确定要对这封邮件执行「${action.label}」吗？\n'
                '来自插件: ${action.pluginName}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('执行'),
                ),
              ],
            ),
      );
      if (ok != true || !mounted) return;
    }

    final actionKey = '${action.pluginId}:${action.actionId}';
    setState(() => _pluginActionLoading = actionKey);
    try {
      final contextJson = jsonEncode({
        'mail_id': mail.id,
        'subject': mail.subject,
        'from': mail.from,
        'to': mail.to,
      });
      await apiPluginCallAction(
        pluginId: action.pluginId,
        actionId: action.actionId,
        contextJson: contextJson,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${action.label} 已提交')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${action.label} 失败，请重试'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pluginActionLoading = null);
    }
  }
}

/// 插件图标名 → Lucide IconData 映射
IconData _pluginIcon(String? iconName) {
  if (iconName == null) return LucideIcons.puzzle;
  const map = {
    'languages': LucideIcons.languages,
    'sparkles': LucideIcons.sparkles,
    'shield': LucideIcons.shield,
    'translate': LucideIcons.languages,
    'summarize': LucideIcons.fileText,
    'tag': LucideIcons.tag,
    'archive': LucideIcons.archive,
    'star': LucideIcons.star,
    'bookmark': LucideIcons.bookmark,
    'lock': LucideIcons.lock,
    'search': LucideIcons.search,
    'zap': LucideIcons.zap,
  };
  return map[iconName] ?? LucideIcons.puzzle;
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool loading;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: loading ? null : onTap,
      icon:
          loading
              ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }
}
