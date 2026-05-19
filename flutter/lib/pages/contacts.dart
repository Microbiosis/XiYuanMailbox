/// 联系人管理页面
library;

import 'package:flutter/material.dart';
import '../utils/breakpoints.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _Contact {
  final String name;
  final String email;
  final String group;
  _Contact({required this.name, required this.email, this.group = ''});
}

class _ContactsPageState extends State<ContactsPage> {
  final _contacts = <_Contact>[
    _Contact(name: '张三', email: 'zhangsan@example.com', group: '工作'),
    _Contact(name: '李四', email: 'lisi@example.com', group: '朋友'),
    _Contact(name: '王五', email: 'wangwu@example.com'),
  ];
  final _searchCtrl = TextEditingController();
  String _filter = '';
  String _groupFilter = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_Contact> get _filtered {
    return _contacts.where((c) {
      if (_filter.isNotEmpty &&
          !c.name.contains(_filter) &&
          !c.email.contains(_filter)) {
        return false;
      }
      if (_groupFilter.isNotEmpty && c.group != _groupFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final compact = Breakpoints.isMobile(context);
    final groups = _contacts
        .map((c) => c.group)
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Scaffold(
      appBar: AppBar(
        title: const Text('联系人'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add),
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
                prefixIcon: Icon(Icons.search),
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
            child: _filtered.isEmpty
                ? const Center(
                    child: Text('暂无联系人',
                        style: TextStyle(color: Colors.grey, fontSize: 15)))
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
                        trailing: c.group.isNotEmpty
                            ? Chip(
                                label: Text(c.group,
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
                  _contacts.add(
                      _Contact(name: nameCtrl.text, email: emailCtrl.text));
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
