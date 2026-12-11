/// 邮件正文（HTML 净化渲染或纯文本）
library;

import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';

import '../../../utils/html_sanitizer.dart';

class MailBodyView extends StatelessWidget {
  final String? bodyHtml;
  final String? bodyText;
  final String? body;
  final bool loading;

  const MailBodyView({
    super.key,
    required this.bodyHtml,
    required this.bodyText,
    required this.body,
    required this.loading,
  });

  static const _textStyle = TextStyle(fontSize: 14, height: 1.6);

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final html = bodyHtml;
    if (html != null && html.isNotEmpty) {
      final safe = sanitizeHtml(html);
      return HtmlWidget(
        safe,
        key: ValueKey(safe),
        textStyle: _textStyle,
        onTapUrl: (url) async => isSafeUrl(url),
        onErrorBuilder: (context, element, error) => SelectableText(
          bodyText ?? body ?? '(渲染失败)',
          style: _textStyle,
        ),
      );
    }
    return SelectableText(
      bodyText ?? body ?? '(无正文)',
      style: _textStyle,
    );
  }
}
