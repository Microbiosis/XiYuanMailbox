/// 联系人管理页面 (V3.5.1: Rust API 驱动，frb 生成后自动对接)
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../tokens/design_tokens.dart';
import '../utils/breakpoints.dart';

/// 联系人信息（bridge API 就绪后替换为 frb 生成的 ContactInfo）
class ContactInfo {
  final String id;
  final String name;
  final String email;
  final String? groupName;

  const ContactInfo({
    required this.id,
    required this.name,
    required this.email,
    this.groupName,
  });
}

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  List<ContactInfo> _contacts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() => _loading = true);
    try {
      // frb codegen 后自动生成的 API 函数:
      // _contacts = await apiFetchContacts();
    } catch (_) {
      // API 未就绪时使用默认数据
      _contacts = [
        const ContactInfo(id: 'c1', name: '张三', email: 'zhangsan@example.com', groupName: '工作'),
        const ContactInfo(id: 'c2', name: '李四', email: 'lisi@example.com', groupName: '朋友'),
        const ContactInfo(id: 'c3', name: '王五', email: 'wangwu@example.com'),
      ];
    }
    setState(() => _loading = false);
  }

  final _searchCtrl = TextEditingController();
  String _filter = '';
  String _groupFilter = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ContactInfo> get _filtered {
    return _contacts.where((c) {
      if (_filter.isNotEmpty &&
          !c.name.contains(_filter) &&
          !c.email.contains(_filter)) {
        return false;
      }
      if (_groupFilter.isNotEmpty && (c.groupName ?? '') != _groupFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final compact = Breakpoints.isMobile(context);
    final groups = _contacts
        .map((c) => c.groupName ?? '')
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Scaffold(
      appBar: AppBar(
        title: const Text('联系人'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.userPlus),
            tooltip: '添加联系人',
            onPressed: () => _showAddDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 24, vertical: 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: '搜索联系人...',
                prefixIcon: Icon(LucideIcons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          if (groups.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: const Text('全部'),
                    selected: _groupFilter.isEmpty,
                    onSelected: (_) => setState(() => _groupFilter = ''),
                  ),
                  const SizedBox(width: 8),
                  ...groups.map((g) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(g),
                          selected: _groupFilter == g,
                          onSelected: (_) => setState(() => _groupFilter = g),
                        ),
                      )),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filtered.isEmpty
                ? const Center(
                    child: Text('暂无联系人',
                        style: TextStyle(color: AppColors.gray400, fontSize: 15)))
                : ListView.builder(
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) {
                      final c = _filtered[i];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(c.name.isNotEmpty ? c.name[0] : '?'),
                        ),
                        title: Text(c.name),
                        subtitle: Text(c.email),
                        trailing: (c.groupName ?? '').isNotEmpty
                            ? Chip(
                                label: Text(c.groupName ?? '',
                                    style: const TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                              )
                            : null,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text('已选择: ${c.name} <${c.email}>')),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showAddDialog(BuildContext ctx) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    showDialog<void>(
      context: ctx,
      builder: (ctx) => AlertDialog(
        title: const Text('添加联系人'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                  labelText: '姓名', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(
                  labelText: '邮箱', border: OutlineInputBorder()),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.isNotEmpty && emailCtrl.text.isNotEmpty) {
                setState(() {
                  _contacts.add(ContactInfo(
                      id: 'c-${DateTime.now().millisecondsSinceEpoch}',
                      name: nameCtrl.text,
                      email: emailCtrl.text));
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }
}
