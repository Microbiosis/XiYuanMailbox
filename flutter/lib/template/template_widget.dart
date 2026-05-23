/// 模板渲染 Flutter Widget
/// 提供邮件模板预览和渲染功能
library;

import 'package:flutter/material.dart';
import 'template_engine.dart';

/// 模板渲染 Widget — 在 Flutter 中预览渲染后的邮件模板
class TemplatePreviewWidget extends StatelessWidget {
  /// 模板字符串
  final String template;

  /// 模板数据
  final Map<String, dynamic> data;

  /// 引擎配置
  final TemplateEngine? engine;

  /// 文本样式
  final TextStyle? style;

  /// 渲染失败时的回退文本
  final String fallback;

  const TemplatePreviewWidget({
    super.key,
    required this.template,
    required this.data,
    this.engine,
    this.style,
    this.fallback = '',
  });

  @override
  Widget build(BuildContext context) {
    final effectiveEngine = engine ?? TemplateEngine();
    final rendered = effectiveEngine.render(template, data);

    return Text(
      rendered ?? fallback,
      style: style ?? DefaultTextStyle.of(context).style,
    );
  }
}

/// 模板编辑器 Widget — 支持实时预览
class TemplateEditorWidget extends StatefulWidget {
  /// 初始模板内容
  final String initialTemplate;

  /// 示例数据 (用于预览)
  final Map<String, dynamic> sampleData;

  /// 引擎配置
  final TemplateEngine? engine;

  /// 模板变更回调
  final ValueChanged<String>? onChanged;

  const TemplateEditorWidget({
    super.key,
    this.initialTemplate = '',
    this.sampleData = const {},
    this.engine,
    this.onChanged,
  });

  @override
  State<TemplateEditorWidget> createState() => _TemplateEditorWidgetState();
}

class _TemplateEditorWidgetState extends State<TemplateEditorWidget> {
  late final TextEditingController _controller;
  late final TemplateEngine _engine;
  String _rendered = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTemplate);
    _engine = widget.engine ?? TemplateEngine();
    _updatePreview();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updatePreview() {
    final template = _controller.text;
    final (valid, err) = _engine.validate(template);
    if (!valid) {
      setState(() {
        _error = err;
        _rendered = '';
      });
      return;
    }

    final result = _engine.render(template, widget.sampleData);
    setState(() {
      _error = null;
      _rendered = result ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 编辑区
        Expanded(
          flex: 1,
          child: TextField(
            controller: _controller,
            maxLines: null,
            expands: true,
            onChanged: (v) {
              widget.onChanged?.call(v);
              _updatePreview();
            },
            decoration: InputDecoration(
              labelText: '模板内容',
              hintText: '{{variable}} / {{#if}} / {{#each}}',
              border: const OutlineInputBorder(),
              errorText: _error,
            ),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
        ),

        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 8),

        // 预览区
        Expanded(
          flex: 1,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                _rendered,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
