/// 模板引擎主入口
/// 替代 Lua XiYuanTemplateEngine.lua (278行) + XiYuanTemplateRenderer.lua (410行)
library;

import 'template_utils.dart' as utils;
import 'template_helpers.dart';

/// 模板语法标记
class _Syntax {
  static const variableStart = '{{';
  static const variableEnd = '}}';
  static const blockStart = '{{#';
  static const blockEnd = '}}';
  static const blockClose = '{{/';
  static const partialStart = '{{>';
  static const helpStart = '{{?';
}

/// 模板引擎
/// 替代 Lua XiYuanTemplateEngine + XiYuanTemplateRenderer
class TemplateEngine {
  final bool strict;
  final bool autoEscape;
  final bool trimWhitespace;
  final String leftDelimiter;
  final String rightDelimiter;
  final Map<String, Function> _helpers = {};
  final Map<String, String> _partials = {};

  TemplateEngine({
    this.strict = false,
    this.autoEscape = true,
    this.trimWhitespace = true,
    this.leftDelimiter = '{{',
    this.rightDelimiter = '}}',
  }) {
    _helpers.addAll(defaultHelpers());
  }

  // ════════════════════════════════════════════════════════════
  // 公共 API
  // ════════════════════════════════════════════════════════════

  /// 渲染模板字符串
  /// 替代 Lua XiYuanTemplateEngine:render + XiYuanTemplateRenderer:render
  String? render(String template, Map<String, dynamic> data) {
    template = _preprocess(template);
    final result = _renderTemplate(template, data, 0);
    if (result == null) return null;
    return _postprocess(result);
  }

  /// 渲染模板对象 (subject + body + html_body)
  /// 替代 Lua XiYuanTemplateEngine:render_template
  Map<String, String>? renderTemplate({
    required String subject,
    required String body,
    String? htmlBody,
    required Map<String, dynamic> data,
  }) {
    final renderedSubject = render(subject, data);
    if (renderedSubject == null) return null;

    final renderedBody = render(body, data);
    if (renderedBody == null) return null;

    String? renderedHtml;
    if (htmlBody != null) {
      renderedHtml = render(htmlBody, data);
    }

    return {
      'subject': renderedSubject,
      'body': renderedBody,
      if (renderedHtml != null) 'html_body': renderedHtml,
    };
  }

  /// 编译模板为可复用函数
  /// 替代 Lua XiYuanTemplateEngine:compile
  String? Function(Map<String, dynamic>) compile(String template) {
    return (Map<String, dynamic> data) => render(template, data);
  }

  /// 验证模板语法
  /// 替代 Lua XiYuanTemplateEngine:validate
  (bool, String?) validate(String template) {
    return utils.validateSyntax(template);
  }

  /// 注册助手函数
  /// 替代 Lua XiYuanTemplateEngine:register_helper
  void registerHelper(String name, Function fn) {
    _helpers[name] = fn;
  }

  /// 获取助手列表
  /// 替代 Lua XiYuanTemplateEngine:list_helpers
  List<String> listHelpers() => _helpers.keys.toList();

  /// 注册部分模板
  /// 替代 Lua XiYuanTemplateEngine:register_partial
  void registerPartial(String name, String template) {
    _partials[name] = template;
  }

  // ════════════════════════════════════════════════════════════
  // 渲染核心 (替代 XiYuanTemplateRenderer)
  // ════════════════════════════════════════════════════════════

  String? _renderTemplate(String template, Map<String, dynamic> data, int depth) {
    if (depth > 100) return '[Error: Template recursion limit exceeded]';

    // 先处理块 (if, each, with)，再处理变量
    var result = _renderBlocks(template, data, depth);
    result = _renderVariables(result, data);
    return result;
  }

  /// 渲染变量 {{expression}}
  String _renderVariables(String template, Map<String, dynamic> data) {
    final leftEsc = RegExp.escape(leftDelimiter);
    final rightEsc = RegExp.escape(rightDelimiter);
    final pattern = RegExp('$leftEsc\\s*(.+?)\\s*$rightEsc');

    return template.replaceAllMapped(pattern, (match) {
      final expr = match.group(1)!;

      // 跳过块标签
      if (expr.startsWith('#') || expr.startsWith('/') || expr.startsWith('?')) {
        return '${match.group(0)}';
      }

      // 助手调用 (带括号)
      if (expr.startsWith('(')) {
        final inner = RegExp(r'\(([^)]+)\)').firstMatch(expr);
        if (inner != null) {
          final parts = inner.group(1)!.split(RegExp(r'\s+'));
          final helperName = parts.first;
          final argsStr = parts.length > 1 ? parts.sublist(1).join(' ') : '';
          if (_helpers.containsKey(helperName)) {
            final args =
                argsStr.isNotEmpty ? utils.parseHelperArgs(argsStr, data, _helpers) : [];
            try {
              final result = Function.apply(_helpers[helperName]!, args);
              return _stringify(result);
            } catch (e) {
              return '[Helper error: $e]';
            }
          }
        }
      }

      // 助手调用 (无括号)
      final helperMatch = RegExp(r'^(\S+)\s+(.+)$').firstMatch(expr);
      if (helperMatch != null) {
        final helperName = helperMatch.group(1)!;
        final argsStr = helperMatch.group(2)!;
        if (_helpers.containsKey(helperName)) {
          final args = utils.parseHelperArgs(argsStr, data, _helpers);
          try {
            final result = Function.apply(_helpers[helperName]!, args);
            return _stringify(result);
          } catch (e) {
            return '[Helper error: $e]';
          }
        }
      }

      // 无参数助手
      if (_helpers.containsKey(expr)) {
        try {
          return _stringify(_helpers[expr]!());
        } catch (e) {
          return '[Helper error: $e]';
        }
      }

      // 变量替换
      final value = utils.getValue(expr, data);
      if (value == null) {
        return strict ? '[Undefined: $expr]' : '';
      }

      if (value is Map) {
        return value.toString();
      }
      if (value is List) {
        return value.join(', ');
      }
      if (value is Function) return '[Function]';

      final str = value.toString();
      return autoEscape && value is String ? utils.htmlEscape(str) : str;
    });
  }

  /// 渲染所有块
  String _renderBlocks(String template, Map<String, dynamic> data, int depth) {
    var result = template;
    result = _renderIfBlocks(result, data, depth);
    result = _renderEachBlocks(result, data, depth);
    result = _renderWithBlocks(result, data, depth);
    result = _renderPartials(result, data, depth);
    return result;
  }

  /// 渲染 {{#if}} 块
  String _renderIfBlocks(String template, Map<String, dynamic> data, int depth) {
    final pattern = RegExp(
      r'\{\{#\s*if\s+(.+?)\s*\}\}(.*?)(?:\{\{#\s*else\s*\}\}(.*?))?\{\{/\s*if\s*\}\}',
      dotAll: true,
    );

    return template.replaceAllMapped(pattern, (match) {
      final condition = match.group(1)!;
      final ifContent = match.group(2) ?? '';
      final elseContent = match.group(3) ?? '';

      final result = utils.evaluateCondition(condition, data);
      final content = result ? ifContent : elseContent;
      return _renderTemplate(content, data, depth + 1) ?? '';
    });
  }

  /// 渲染 {{#each}} 块
  String _renderEachBlocks(String template, Map<String, dynamic> data, int depth) {
    // {{#each (helper args)}} ... {{/each}}
    var result = template.replaceAllMapped(
      RegExp(r'\{\{#\s*each\s+\(([^)]+)\)\s*\}\}(.*?)\{\{/\s*each\s*\}\}', dotAll: true),
      (match) {
        final helperExpr = match.group(1)!;
        final content = match.group(2) ?? '';
        final parts = helperExpr.split(RegExp(r'\s+'));
        final helperName = parts.first;
        final argsStr = parts.length > 1 ? parts.sublist(1).join(' ') : '';

        if (!_helpers.containsKey(helperName)) return '';

        final args =
            argsStr.isNotEmpty ? utils.parseHelperArgs(argsStr, data, _helpers) : [];
        dynamic array;
        try {
          array = Function.apply(_helpers[helperName]!, args);
        } catch (_) {
          return '';
        }

        if (array is! List || array.isEmpty) return '';

        final results = <String>[];
        for (var i = 0; i < array.length; i++) {
          final loopData = utils.deepCopy(data) as Map<String, dynamic>;
          loopData['this'] = array[i];
          loopData['_index'] = i + 1;
          loopData['_first'] = i == 0;
          loopData['_last'] = i == array.length - 1;
          results.add(content.replaceAll('{{this}}', array[i].toString()));
        }
        return results.join();
      },
    );

    // {{#each array as item}} ... {{/each}}
    result = result.replaceAllMapped(
      RegExp(r'\{\{#\s*each\s+(\S+)\s+as\s+(\S+)\s*\}\}(.*?)\{\{/\s*each\s*\}\}',
          dotAll: true),
      (match) {
        final arrayExpr = match.group(1)!;
        final itemName = match.group(2)!;
        final content = match.group(3) ?? '';

        final array = utils.getValue(arrayExpr, data);
        if (array is! List || array.isEmpty) return '';

        final results = <String>[];
        for (var i = 0; i < array.length; i++) {
          final loopData = utils.deepCopy(data) as Map<String, dynamic>;
          loopData[itemName] = array[i];
          loopData['_index'] = i + 1;
          loopData['_first'] = i == 0;
          loopData['_last'] = i == array.length - 1;
          results.add(_renderTemplate(content, loopData, depth + 1) ?? '');
        }
        return results.join();
      },
    );

    // {{#each array}} ... {{/each}}
    result = result.replaceAllMapped(
      RegExp(r'\{\{#\s*each\s+(\w+)\s*\}\}(.*?)\{\{/\s*each\s*\}\}', dotAll: true),
      (match) {
        final arrayExpr = match.group(1)!;
        final content = match.group(2) ?? '';

        final array = utils.getValue(arrayExpr, data);
        if (array is! List || array.isEmpty) return '';

        final results = <String>[];
        for (var i = 0; i < array.length; i++) {
          final loopData = utils.deepCopy(data) as Map<String, dynamic>;
          loopData['this'] = array[i];
          loopData['_this'] = array[i];
          loopData['_index'] = i + 1;
          loopData['_first'] = i == 0;
          loopData['_last'] = i == array.length - 1;
          results.add(_renderTemplate(content, loopData, depth + 1) ?? '');
        }
        return results.join();
      },
    );

    return result;
  }

  /// 渲染 {{#with}} 块
  String _renderWithBlocks(String template, Map<String, dynamic> data, int depth) {
    return template.replaceAllMapped(
      RegExp(r'\{\{#\s*with\s+(.+?)\s*\}\}(.*?)\{\{/\s*with\s*\}\}', dotAll: true),
      (match) {
        final expr = match.group(1)!;
        final content = match.group(2) ?? '';

        final value = utils.getValue(expr, data);
        if (value == null) return '';

        final withData = utils.deepCopy(data) as Map<String, dynamic>;
        withData['_this'] = value;
        if (value is Map) {
          for (final entry in (value as Map).entries) {
            if (entry.key is String) {
              withData[entry.key as String] = entry.value;
            }
          }
        }

        return _renderTemplate(content, withData, depth + 1) ?? '';
      },
    );
  }

  /// 渲染 {{>partial}} 部分
  String _renderPartials(String template, Map<String, dynamic> data, int depth) {
    final pattern = RegExp(r'\{\{>\s*(\S+)\s*\}\}');
    return template.replaceAllMapped(pattern, (match) {
      final name = match.group(1)!;
      final partial = _partials[name];
      if (partial == null) return '[Partial not found: $name]';
      return _renderTemplate(partial, data, depth + 1) ?? '';
    });
  }

  // ════════════════════════════════════════════════════════════
  // 辅助方法
  // ════════════════════════════════════════════════════════════

  String _preprocess(String template) {
    if (trimWhitespace) {
      template = template.replaceAll(RegExp(r'[ \t]*\n[ \t]*'), '\n');
    }
    return template;
  }

  String _postprocess(String result) {
    if (trimWhitespace) {
      result = result.replaceAll(RegExp(r'\n\n+'), '\n\n');
      result = result.replaceAll(RegExp(r'\n\s*\n$'), '\n');
    }
    return result;
  }

  String _stringify(dynamic value) {
    if (value is List) return value.join(', ');
    if (value is Map) return value.toString();
    return value.toString();
  }
}
