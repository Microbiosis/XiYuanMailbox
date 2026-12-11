/// 模板编辑器 — 实时编辑 + 预览
///
/// 左侧编辑区（monospace 字体，语法提示），右侧预览区（调用 Rust 模板引擎渲染）。
/// 比例 1:1，支持响应式布局（窄屏时上下排列）。
library;

import 'package:flutter/material.dart';
import '../bridge/api/template.dart' as api;
import '../tokens/design_tokens.dart';

class TemplateEditorWidget extends StatefulWidget {
  final String? initialTemplate;
  final String? initialContext;
  final ValueChanged<String>? onTemplateChanged;

  const TemplateEditorWidget({
    super.key,
    this.initialTemplate,
    this.initialContext,
    this.onTemplateChanged,
  });

  @override
  State<TemplateEditorWidget> createState() => _TemplateEditorWidgetState();
}

class _TemplateEditorWidgetState extends State<TemplateEditorWidget> {
  late TextEditingController _templateCtrl;
  late TextEditingController _contextCtrl;
  String _preview = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _templateCtrl = TextEditingController(
      text: widget.initialTemplate ?? '你好 {{name}}，欢迎使用 {{app}}！',
    );
    _contextCtrl = TextEditingController(
      text: widget.initialContext ?? '{"name":"用户","app":"汐源邮箱"}',
    );
    _templateCtrl.addListener(_onChanged);
    _contextCtrl.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _render());
  }

  @override
  void dispose() {
    _templateCtrl.removeListener(_onChanged);
    _contextCtrl.removeListener(_onChanged);
    _templateCtrl.dispose();
    _contextCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    widget.onTemplateChanged?.call(_templateCtrl.text);
    _render();
  }

  Future<void> _render() async {
    final template = _templateCtrl.text;
    final context = _contextCtrl.text.trim();

    if (template.isEmpty) {
      setState(() {
        _preview = '';
        _error = null;
      });
      return;
    }

    try {
      final result = await api.apiTemplateRender(
        template: template,
        contextJson: context.isEmpty ? '{}' : context,
      );
      if (mounted) {
        setState(() {
          _preview = result;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final narrow = constraints.maxWidth < 600;
        if (narrow) {
          return Column(
            children: [
              _buildEditor(),
              const Divider(height: 1, color: AppColors.gray200),
              _buildPreview(),
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 1, child: _buildEditor()),
            const VerticalDivider(width: 1, color: AppColors.gray200),
            Expanded(flex: 1, child: _buildPreview()),
          ],
        );
      },
    );
  }

  Widget _buildEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            '模板',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: AppText.sm,
              color: AppColors.gray400,
            ),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.gray200),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: TextField(
              controller: _templateCtrl,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: AppText.sm,
              ),
              decoration: const InputDecoration(
                hintText: '{{variable}} / {{#if}} / {{#each}}',
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(8),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            '上下文 (JSON)',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: AppText.sm,
              color: AppColors.gray400,
            ),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.gray200),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: TextField(
              controller: _contextCtrl,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: AppText.sm,
              ),
              decoration: const InputDecoration(
                hintText: '{"key": "value"}',
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(8),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            '预览',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: AppText.sm,
              color: AppColors.gray400,
            ),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.gray50,
              border: Border.all(color: AppColors.gray200),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child:
                _error != null
                    ? Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                      ),
                    )
                    : SelectableText(
                      _preview.isEmpty ? '(输入模板后自动预览)' : _preview,
                      style: const TextStyle(fontSize: AppText.sm),
                    ),
          ),
        ),
      ],
    );
  }
}
