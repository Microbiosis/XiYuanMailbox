/// 搜索已安装插件对话框（自持 controller，正确 dispose）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../services/plugin_store_service.dart';
import '../../../tokens/design_tokens.dart';

Future<void> showSearchDialog(BuildContext context) {
  final store = context.read<PluginStoreService>();
  return showDialog<void>(
    context: context,
    builder: (_) => _SearchDialog(store: store),
  );
}

class _SearchDialog extends StatefulWidget {
  final PluginStoreService store;

  const _SearchDialog({required this.store});

  @override
  State<_SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends State<_SearchDialog> {
  final _ctrl = TextEditingController();
  List<PluginInfo> _results = [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    final lower = q.toLowerCase();
    setState(() {
      _results =
          widget.store.installedPlugins
              .where(
                (p) =>
                    p.name.toLowerCase().contains(lower) ||
                    p.id.toLowerCase().contains(lower),
              )
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('搜索已安装插件'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '输入插件名称或 ID',
                prefixIcon: Icon(LucideIcons.search),
              ),
              onChanged: _onChanged,
            ),
            const SizedBox(height: 12),
            if (_results.isNotEmpty)
              SizedBox(
                height: 200,
                child: ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (ctx, i) {
                    final p = _results[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(LucideIcons.puzzle, size: 20),
                      title: Text(p.name),
                      subtitle: Text(
                        p.id,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.store.selectPlugin(p.id);
                      },
                    );
                  },
                ),
              ),
            if (_ctrl.text.isNotEmpty && _results.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  '未找到匹配的插件',
                  style: TextStyle(color: AppColors.gray400),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
