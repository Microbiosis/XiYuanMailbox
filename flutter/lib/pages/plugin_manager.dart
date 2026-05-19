/// 插件管理页面 — 安全管道 UI 拦截
///
/// 工作流：
///   1. 用户粘贴源码 / 填入 URL
///   2. 点击「审查」→ Rust apiPluginInspect() 解析 Manifest
///   3. 展示权限弹窗，用户确认
///   4. 点击「安装」→ Rust apiPluginInstall() 加载到沙箱
library;

import 'package:flutter/material.dart';
import '../bridge/api.dart';

class PluginManagerPage extends StatefulWidget {
  const PluginManagerPage({super.key});

  @override
  State<PluginManagerPage> createState() => _PluginManagerPageState();
}

class _PluginManagerPageState extends State<PluginManagerPage> {
  final _sourceCtrl = TextEditingController();
  PluginInspectResult? _inspectResult;
  bool _inspecting = false;
  bool _installing = false;
  String? _error;

  @override
  void dispose() {
    _sourceCtrl.dispose();
    super.dispose();
  }

  Future<void> _inspect() async {
    setState(() {
      _inspecting = true;
      _error = null;
      _inspectResult = null;
    });

    try {
      final result = await apiPluginInspect(sourceCode: _sourceCtrl.text);
      setState(() => _inspectResult = result);
      if (!result.passed) {
        setState(() => _error = result.error ?? '审查未通过');
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _inspecting = false);
    }
  }

  Future<void> _install() async {
    setState(() => _installing = true);
    try {
      await apiPluginInstall(sourceCode: _sourceCtrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('插件「${_inspectResult?.name}」已安装'),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _inspectResult = null;
          _sourceCtrl.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('安装失败: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('插件管理')),
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          final compact = constraints.maxWidth < 600;
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 12 : 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 源码输入区
                  TextField(
                    controller: _sourceCtrl,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: '插件源码（Lua）',
                      hintText:
                          '--@name: 邮件翻译\n--@id: com.github.user.translator\n--@permission: network\n\nreturn { run = function() end }',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    style:
                        const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  ),
                  const SizedBox(height: 16),

                  // 审查按钮
                  FilledButton.icon(
                    onPressed: _inspecting ? null : _inspect,
                    icon: _inspecting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.security),
                    label: const Text('审查插件'),
                  ),
                  const SizedBox(height: 16),

                  // 错误提示
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber, color: Colors.red.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(_error!,
                                  style:
                                      TextStyle(color: Colors.red.shade700))),
                        ],
                      ),
                    ),

                  // 审查结果
                  if (_inspectResult != null && _inspectResult!.passed) ...[
                    const SizedBox(height: 16),
                    _buildResultCard(_inspectResult!),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _installing
                          ? null
                          : () => _showConfirmDialog(context),
                      icon: _installing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.download),
                      label: const Text('安装插件'),
                      style:
                          FilledButton.styleFrom(backgroundColor: Colors.green),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildResultCard(PluginInspectResult r) {
    final riskColor = r.riskLevel <= 3
        ? Colors.green
        : r.riskLevel <= 6
            ? Colors.orange
            : Colors.red;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.verified, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(r.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16))),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: riskColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('风险 ${r.riskLevel}/10',
                      style: TextStyle(
                          color: riskColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _infoLine('ID', r.id),
            if (r.version != null) _infoLine('版本', r.version!),
            const SizedBox(height: 8),
            const Text('申请权限：',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 4),
            if (r.permissions.isEmpty)
              const Text('  · 无特殊权限',
                  style: TextStyle(color: Colors.green, fontSize: 13))
            else
              ...r.permissions.map((p) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Row(
                      children: [
                        Icon(_permIcon(p), size: 14, color: _permColor(p)),
                        const SizedBox(width: 4),
                        Text(p,
                            style:
                                TextStyle(color: _permColor(p), fontSize: 13)),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _infoLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          SizedBox(
              width: 48,
              child: Text(label,
                  style: const TextStyle(color: Colors.grey, fontSize: 12))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  void _showConfirmDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('安装「${_inspectResult!.name}」？'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_inspectResult!.riskLevel >= 7)
              Container(
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.red.shade700, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('⚠️ 高风险插件，请确认来源可信',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            Text('将授予以下权限：',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
            const SizedBox(height: 8),
            ..._inspectResult!.permissions.map((p) => Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 4),
                  child: Row(children: [
                    Icon(_permIcon(p), size: 16, color: _permColor(p)),
                    const SizedBox(width: 6),
                    Text(p,
                        style: TextStyle(fontSize: 13, color: _permColor(p))),
                  ]),
                )),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _install();
            },
            child: const Text('确认安装'),
          ),
        ],
      ),
    );
  }

  IconData _permIcon(String perm) {
    if (perm.contains('network')) {
      return Icons.wifi;
    }
    if (perm.contains('vault')) {
      return Icons.vpn_key;
    }
    if (perm.contains('mail.read') || perm.contains('mail.write')) {
      return Icons.email;
    }
    if (perm.contains('mail.send')) {
      return Icons.send;
    }
    if (perm.contains('file')) {
      return Icons.folder;
    }
    return Icons.check_circle_outline;
  }

  Color _permColor(String perm) {
    if (perm.contains('network') ||
        perm.contains('vault.write') ||
        perm.contains('mail.send')) {
      return Colors.orange;
    }
    return Colors.blueGrey;
  }
}
