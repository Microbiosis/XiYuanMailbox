/// 写邮件页面
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/mail_service.dart';
import '../utils/breakpoints.dart';

class ComposePage extends StatefulWidget {
  const ComposePage({super.key});

  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final _toCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _ccCtrl = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    // 支持从 MailDetailPage 传入的预填充参数（回复/转发）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, String?>) {
        if (args['to'] != null) _toCtrl.text = args['to']!;
        if (args['subject'] != null) _subjectCtrl.text = args['subject']!;
        if (args['body'] != null) _bodyCtrl.text = args['body']!;
        if (args['cc'] != null) _ccCtrl.text = args['cc']!;
      }
    });
  }

  @override
  void dispose() {
    _toCtrl.dispose();
    _subjectCtrl.dispose();
    _bodyCtrl.dispose();
    _ccCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final result = await context.read<MailService>().send(
        to: _toCtrl.text,
        subject: _subjectCtrl.text,
        body: _bodyCtrl.text,
        cc: _ccCtrl.text.isNotEmpty ? _ccCtrl.text : null,
      );
      if (!mounted) return;
      if (result.success) {
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message ?? '发送失败，请稍后重试'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('写邮件'),
        actions: [
          TextButton(
            onPressed: _sending ? null : _send,
            child:
                _sending
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : Text(
                      '发送',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          final hPadding = Breakpoints.horizontalPadding(context);
          final compact = constraints.maxWidth < 400;
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: compact ? double.infinity : 640,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _toCtrl,
                    decoration: const InputDecoration(
                      labelText: '收件人',
                      hintText: 'email@example.com',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ccCtrl,
                    decoration: const InputDecoration(
                      labelText: '抄送 (CC)',
                      hintText: 'cc@example.com',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _subjectCtrl,
                    decoration: const InputDecoration(
                      labelText: '主题',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bodyCtrl,
                    minLines: compact ? 8 : 12,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      labelText: '正文',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (compact)
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _send,
                        icon:
                            _sending
                                ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color:
                                        Theme.of(context).colorScheme.onPrimary,
                                  ),
                                )
                                : const Icon(LucideIcons.send),
                        label: const Text('发送'),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
