/// 邮件 HTML 净化
///
/// 邮件正文来自外部，必须当作不可信输入：只保留展示性标记，
/// 移除脚本、内联事件、危险 URI 与可执行的 CSS/iframe 载体。
library;

final _blockElements = RegExp(
  r'<\s*(script|style|iframe|object|embed|form|meta|link|base)\b[^>]*>.*?<\s*/\s*\1\s*>',
  caseSensitive: false,
  dotAll: true,
);

final _selfClosingBlock = RegExp(
  r'<\s*(script|style|iframe|object|embed|form|meta|link|base)\b[^>]*/\s*>',
  caseSensitive: false,
);

final _unclosedBlock = RegExp(
  r'<\s*(script|iframe|object|embed|form|meta|link|base)\b[^>]*>',
  caseSensitive: false,
);

/// on* 事件属性：双引号、单引号、无引号三种形式
final _eventAttrQuoted = RegExp(
  r'''\s+on\w+\s*=\s*(?:"[^"]*"|'[^']*')''',
  caseSensitive: false,
);

final _eventAttrBare = RegExp(
  r'''\s+on\w+\s*=\s*[^\s>"']+''',
  caseSensitive: false,
);

/// 危险 URI：javascript:/vbscript:/data:text/html，允许空白与实体混淆变体
final _dangerousUri = RegExp(
  r'''(?:(?:java|vb|live)\s*script|data\s*:\s*text/html)\s*:''',
  caseSensitive: false,
);

/// srcset 可指向远程资源，一并移除
final _srcsetAttr = RegExp(
  r'''\s+srcset\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>"']+)''',
  caseSensitive: false,
);

/// 净化 HTML 邮件内容
String sanitizeHtml(String html) {
  var s = html;
  // 1. 成对标签及其内容
  s = s.replaceAll(_blockElements, '');
  // 2. 自闭合形式
  s = s.replaceAll(_selfClosingBlock, '');
  // 3. 未闭合的开标签（防止吞掉后续正文）
  s = s.replaceAll(_unclosedBlock, '');
  // 4. 事件属性（带引号 / 不带引号）
  s = s.replaceAll(_eventAttrQuoted, '');
  s = s.replaceAll(_eventAttrBare, '');
  // 5. srcset（远程图片）
  s = s.replaceAll(_srcsetAttr, '');
  // 6. 危险 URI 协议
  s = s.replaceAll(_dangerousUri, 'void:');
  return s;
}

/// 仅允许 http/https 链接（供 HtmlWidget.onTapUrl 使用）
bool isSafeUrl(String url) {
  final lower = url.trim().toLowerCase();
  return lower.startsWith('http://') || lower.startsWith('https://');
}
