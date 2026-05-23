/// 模板引擎工具函数
/// 替代 Lua XiYuanTemplateUtils.lua (255行)
library;

/// 获取嵌套值 (支持点号路径: "user.name")
/// 替代 Lua XiYuanTemplateUtils.get_value
Object? getValue(String path, Map<String, dynamic> data) {
  final parts = path.split('.');
  dynamic value = data;

  for (final part in parts) {
    if (value is! Map) return null;
    final map = value as Map;

    if (part == 'first' && map is List && map.isNotEmpty) {
      value = map.first;
    } else if (part == 'last' && map is List && map.isNotEmpty) {
      value = map.last;
    } else if (part == 'size' && map is List) {
      value = map.length;
    } else {
      value = map[part];
    }
    if (value == null) return null;
  }
  return value;
}

/// 深度拷贝
/// 替代 Lua XiYuanTemplateUtils.deep_copy
dynamic deepCopy(dynamic obj) {
  if (obj is Map) {
    return obj.map((k, v) => MapEntry(k, deepCopy(v)));
  }
  if (obj is List) {
    return obj.map(deepCopy).toList();
  }
  return obj;
}

/// HTML 转义
/// 替代 Lua XiYuanTemplateUtils.html_escape
String htmlEscape(String str) {
  return str
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

/// 评估条件表达式
/// 替代 Lua XiYuanTemplateUtils.evaluate_condition
bool evaluateCondition(String condition, Map<String, dynamic> data) {
  condition = condition.trim();

  var negated = false;
  if (condition.startsWith('not')) {
    negated = true;
    condition = condition.substring(3).trim();
  }

  final value = getValue(condition, data);

  if (value == null || value == false) return !negated;
  if (value is String) return !negated;
  if (value is List || value is Map) return !negated;
  if (value is num && value == 0) return negated;
  return !negated;
}

/// 解析助手参数
/// 替代 Lua XiYuanTemplateUtils.parse_helper_args
List<dynamic> parseHelperArgs(
  String argsStr,
  Map<String, dynamic> data,
  Map<String, Function> helpers,
) {
  final args = <dynamic>[];
  var i = 0;

  while (i < argsStr.length) {
    final c = argsStr[i];

    if (c == ' ' || c == '\t') {
      i++;
    } else if (c == '"' || c == "'") {
      final quote = c;
      final start = i + 1;
      i++;
      while (i < argsStr.length) {
        if (argsStr[i] == quote && (i == 0 || argsStr[i - 1] != '\\')) break;
        i++;
      }
      args.add(argsStr.substring(start, i));
      i++;
    } else if (c == '(') {
      final endParen = argsStr.indexOf(')', i);
      if (endParen > 0) {
        final inner = argsStr.substring(i + 1, endParen);
        final helperName = inner.split(RegExp(r'\s+')).first;
        final helperArgsStr =
            inner.length > helperName.length ? inner.substring(helperName.length).trim() : '';
        if (helpers.containsKey(helperName)) {
          final helperArgs =
              helperArgsStr.isNotEmpty ? parseHelperArgs(helperArgsStr, data, helpers) : [];
          try {
            args.add(Function.apply(helpers[helperName]!, helperArgs));
          } catch (_) {}
        }
        i = endParen + 1;
      } else {
        i++;
      }
    } else {
      final start = i;
      while (i < argsStr.length && argsStr[i] != ' ' && argsStr[i] != '\t' && argsStr[i] != ',') {
        i++;
      }
      final token = argsStr.substring(start, i);
      if (token.isNotEmpty) {
        if (RegExp(r'^[a-zA-Z_]').hasMatch(token)) {
          final value = getValue(token, data);
          args.add(value ?? token);
        } else {
          args.add(num.tryParse(token) ?? token);
        }
      }
    }
  }
  return args;
}

/// 验证模板语法
/// 替代 Lua XiYuanTemplateUtils.parse_syntax
(String?, bool) validateSyntax(String template) {
  var depth = 0;
  final blockOpen = RegExp(r'\{\{#');
  final blockClose = RegExp(r'\{\{/\s*[a-zA-Z_]\w*\s*\}\}');

  var pos = 0;
  while (pos < template.length) {
    final openMatch = blockOpen.firstMatch(template.substring(pos));
    final closeMatch = blockClose.firstMatch(template.substring(pos));

    if (openMatch != null &&
        (closeMatch == null || openMatch.start <= closeMatch.start)) {
      depth++;
      pos += openMatch.start + 1;
    } else if (closeMatch != null) {
      depth--;
      pos += closeMatch.start + 1;
      if (depth < 0) return ('Unexpected closing tag', false);
    } else {
      break;
    }
  }

  if (depth > 0) return ('Unclosed block tag', false);
  return (null, true);
}
