/// 写邮件页面

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/mail_service.dart';
import '../models/mail.dart';

class ComposePage extends StatefulWidget {
  const ComposePage({super.key});

  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final _toCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _toCtrl.dispose();
    _subjectCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final mail = Mail(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        from: '', // 由 Rust 侧填充
        to: _toCtrl.text,
        subject: _subjectCtrl.text,
        body: _bodyCtrl.text,
      );
      await context.read<MailService>().send(mail);
      if (mounted) Navigator.pop(context);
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
            child: _sending
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('发送', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _toCtrl, decoration: const InputDecoration(labelText: '收件人', hintText: 'email@example.com')),
            const SizedBox(height: 8),
            TextField(controller: _subjectCtrl, decoration: const InputDecoration(labelText: '主题')),
            const SizedBox(height: 8),
            Expanded(
              child: TextField(
                controller: _bodyCtrl,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(labelText: '正文', border: OutlineInputBorder()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
