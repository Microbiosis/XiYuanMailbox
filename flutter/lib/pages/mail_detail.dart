/// 邮件详情页 — 完整邮件查看 + 操作
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../bridge/api.dart';
import '../../bridge/api/app.dart';
import '../../bridge/api/models.dart';
import '../../bridge/api/plugin_actions.dart';
import '../../services/ai_service.dart';
import '../../services/mail_service.dart';
import '../../tokens/design_tokens.dart';
import '../../utils/breakpoints.dart';
import '../../utils/formatters.dart';
import 'mail_detail/widgets/ai_result_card.dart';
import 'mail_detail/widgets/mail_action_bar.dart';
import 'mail_detail/widgets/mail_attachments_section.dart';
import 'mail_detail/widgets/mail_body_view.dart';
import 'mail_detail/widgets/mail_header_section.dart';
import 'mail_detail/widgets/mail_tag_chips.dart';

class MailDetailPage extends StatefulWidget {
  const MailDetailPage({super.key});

  @override
  State<MailDetailPage> createState() => _MailDetailPageState();
}

class _MailDetailPageState extends State<MailDetailPage> {
  MailInfo? _fullMail;
  List<PluginActionInfo> _pluginActions = [];

  // 局部状态：只重建受影响的子树，而不是整页
  final _loadingBody = ValueNotifier<bool>(false);
  final _downloading = ValueNotifier<String?>(null);
  final _aiLoading = ValueNotifier<bool>(false);
  final _aiResult = ValueNotifier<String?>(null);
  final _aiAction = ValueNotifier<String?>(null);
  final _pluginActionLoading = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchFullMail();
      _loadPluginActions();
    });
  }

  @override
  void dispose() {
    _loadingBody.dispose();
    _downloading.dispose();
    _aiLoading.dispose();
    _aiResult.dispose();
    _aiAction.dispose();
    _pluginActionLoading.dispose();
    super.dispose();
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
    _loadingBody.value = true;
    try {
      _fullMail = await apiStorageFetchMail(mailId: mail.id);
    } catch (_) {
      _fullMail = mail;
    } finally {
      _loadingBody.value = false;
    }
  }

  Future<void> _downloadAttachment(AttachmentInfo att, String mailId) async {
    _downloading.value = att.filename;
    try {
      final response = await apiDownloadAttachment(
        mailId: mailId,
        filename: att.filename,
      );
      final json = jsonDecode(utf8.decode(response)) as Map<String, dynamic>;
      final base64 = json['content_base64'] as String? ?? '';
      final bytes = base64Decode(base64);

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
            content: Text('已保存: ${att.filename} (${formatSize(att.size)})'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('下载失败，请重试')));
      }
    } finally {
      _downloading.value = null;
    }
  }

  Future<void> _delete(MailInfo mail) async {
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
    await context.read<MailService>().delete(mail.id);
    if (mounted) navigator.pop();
  }

  Future<void> _aiSummarize(MailInfo mail) async {
    _aiLoading.value = true;
    _aiAction.value = '摘要';
    _aiResult.value = null;
    try {
      final text =
          '${mail.from}: ${mail.subject}\n\n${mail.bodyText ?? mail.body ?? ""}';
      final result = await AiService.summarize(text);
      if (mounted) _aiResult.value = result;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('AI 摘要失败，请重试')));
      }
    } finally {
      _aiLoading.value = false;
    }
  }

  Future<void> _aiTranslate(MailInfo mail) async {
    _aiLoading.value = true;
    _aiAction.value = '翻译';
    _aiResult.value = null;
    try {
      final text = mail.bodyText ?? mail.body ?? mail.subject;
      final result = await AiService.translate(text);
      if (mounted) _aiResult.value = result;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('AI 翻译失败，请重试')));
      }
    } finally {
      _aiLoading.value = false;
    }
  }

  Future<void> _callPluginAction(PluginActionInfo action, MailInfo mail) async {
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
    _pluginActionLoading.value = actionKey;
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
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${action.label} 失败，请重试'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      _pluginActionLoading.value = null;
    }
  }

  void _composeReply(MailInfo mail, {bool all = false, bool forward = false}) {
    final args = <String, String>{};
    if (forward) {
      args['subject'] = 'Fwd: ${mail.subject}';
      args['body'] =
          '\n\n---------- 转发邮件 ----------\n'
          '发件人: ${mail.from}\n'
          '时间: ${mail.date ?? ""}\n\n'
          '${mail.bodyText ?? mail.body ?? ""}';
    } else {
      args['to'] = mail.from;
      args['subject'] = 'Re: ${mail.subject}';
      if (all && mail.cc != null) args['cc'] = mail.cc!;
    }
    Navigator.pushNamed(context, '/compose', arguments: args);
  }

  @override
  Widget build(BuildContext context) {
    final routeMail = ModalRoute.of(context)!.settings.arguments as MailInfo;
    final mail = _fullMail ?? routeMail;
    final mailService = context.read<MailService>();
    final hPadding = Breakpoints.horizontalPadding(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(mail.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon:
                mail.isStarred
                    ? const Icon(LucideIcons.star, color: AppColors.warning)
                    : const Icon(LucideIcons.star),
            onPressed: () => mailService.toggleStar(mail.id),
            tooltip: mail.isStarred ? '取消星标' : '添加星标',
          ),
          IconButton(
            icon:
                mail.isRead
                    ? const Icon(LucideIcons.mail)
                    : const Icon(LucideIcons.mailOpen),
            onPressed: () => mailService.toggleRead(mail.id),
            tooltip: mail.isRead ? '标记未读' : '标记已读',
          ),
          IconButton(
            icon: const Icon(LucideIcons.trash2, color: AppColors.error),
            onPressed: () => _delete(mail),
            tooltip: '删除',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MailHeaderSection(mail: mail),
            const SizedBox(height: 8),
            MailTagChips(tags: mail.tags),
            ValueListenableBuilder<String?>(
              valueListenable: _downloading,
              builder:
                  (context, downloading, child) => MailAttachmentsSection(
                    attachments: mail.attachments,
                    downloading: downloading,
                    onDownload: (a) => _downloadAttachment(a, mail.id),
                  ),
            ),
            const Divider(),
            ValueListenableBuilder<bool>(
              valueListenable: _loadingBody,
              builder:
                  (context, loading, child) => MailBodyView(
                    bodyHtml: mail.bodyHtml,
                    bodyText: mail.bodyText,
                    body: mail.body,
                    loading: loading,
                  ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<bool>(
              valueListenable: _aiLoading,
              builder:
                  (context, loading, child) => ValueListenableBuilder<String?>(
                    valueListenable: _aiResult,
                    builder:
                        (context, result, child) =>
                            ValueListenableBuilder<String?>(
                              valueListenable: _aiAction,
                              builder:
                                  (context, action, child) => AiResultCard(
                                    loading: loading,
                                    action: action,
                                    result: result,
                                    onClose: () {
                                      _aiResult.value = null;
                                      _aiAction.value = null;
                                    },
                                  ),
                            ),
                  ),
            ),
            const SizedBox(height: 16),
            const Divider(),
          ],
        ),
      ),
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: _aiLoading,
        builder:
            (context, aiLoading, child) => ValueListenableBuilder<String?>(
              valueListenable: _pluginActionLoading,
              builder:
                  (context, pluginLoading, child) => MailActionBar(
                    mail: mail,
                    pluginActions: _pluginActions,
                    pluginActionLoading: pluginLoading,
                    aiLoading: aiLoading,
                    onReply: () => _composeReply(mail),
                    onReplyAll: () => _composeReply(mail, all: true),
                    onForward: () => _composeReply(mail, forward: true),
                    onSummarize: () => _aiSummarize(mail),
                    onTranslate: () => _aiTranslate(mail),
                    onPluginAction: (a) => _callPluginAction(a, mail),
                  ),
            ),
      ),
    );
  }
}
