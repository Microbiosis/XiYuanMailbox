/// 联系人管理页面 — redb 持久化，通过 frb 直通轨调用 Rust API
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../bridge/api.dart';
import '../bridge/api/models.dart';
import '../tokens/design_tokens.dart';
import '../utils/breakpoints.dart';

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
      _contacts = await apiFetchContacts();
    } catch (_) {
      _contacts = [];
    }
    if (mounted) setState(() => _loading = false);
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
    final groups =
        _contacts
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
              horizontal: compact ? 12 : 24,
              vertical: 8,
            ),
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
                  ...groups.map(
                    (g) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(g),
                        selected: _groupFilter == g,
                        onSelected: (_) => setState(() => _groupFilter = g),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child:
                _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _filtered.isEmpty
                    ? const Center(
                      child: Text(
                        '暂无联系人',
                        style: TextStyle(
                          color: AppColors.gray400,
                          fontSize: 15,
                        ),
                      ),
                    )
                    : ListView.builder(
                      itemCount: _filtered.length,
                      itemBuilder: (_, i) {
                        final c = _filtered[i];
                        return Dismissible(
                          key: ValueKey(c.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: AppColors.error,
                            child: const Icon(
                              LucideIcons.trash2,
                              color: AppColors.white,
                            ),
                          ),
                          confirmDismiss: (_) async {
                            return await showDialog<bool>(
                              context: context,
                              builder:
                                  (ctx) => AlertDialog(
                                    title: const Text('删除联系人'),
                                    content: Text('确定删除 ${c.name}？'),
                                    actions: [
                                      TextButton(
                                        onPressed:
                                            () => Navigator.pop(ctx, false),
                                        child: const Text('取消'),
                                      ),
                                      FilledButton(
                                        onPressed:
                                            () => Navigator.pop(ctx, true),
                                        child: const Text('删除'),
                                      ),
                                    ],
                                  ),
                            );
                          },
                          onDismissed: (_) => _deleteContact(c.id),
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Text(c.name.isNotEmpty ? c.name[0] : '?'),
                            ),
                            title: Text(c.name),
                            subtitle: Text(c.email),
                            trailing:
                                (c.groupName ?? '').isNotEmpty
                                    ? Chip(
                                      label: Text(
                                        c.groupName ?? '',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    )
                                    : null,
                            onTap: () => _showEditDialog(context, c),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteContact(String id) async {
    try {
      await apiDeleteContact(id: id);
      await _loadContacts();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('联系人已删除')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('删除失败，请重试')));
      }
    }
  }

  void _showAddDialog(BuildContext ctx) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final groupCtrl = TextEditingController();
    showDialog<void>(
      context: ctx,
      builder:
          (ctx) => AlertDialog(
            title: const Text('添加联系人'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '姓名',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: '邮箱',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: '电话（可选）',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: groupCtrl,
                    decoration: const InputDecoration(
                      labelText: '分组（可选）',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.isEmpty || emailCtrl.text.isEmpty) return;
                  try {
                    await apiAddContact(
                      name: nameCtrl.text,
                      email: emailCtrl.text,
                      phone: phoneCtrl.text.isEmpty ? null : phoneCtrl.text,
                      groupName: groupCtrl.text.isEmpty ? null : groupCtrl.text,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadContacts();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('添加失败，请检查输入')),
                      );
                    }
                  }
                },
                child: const Text('添加'),
              ),
            ],
          ),
    );
  }

  void _showEditDialog(BuildContext ctx, ContactInfo contact) {
    final nameCtrl = TextEditingController(text: contact.name);
    final emailCtrl = TextEditingController(text: contact.email);
    final phoneCtrl = TextEditingController(text: contact.phone ?? '');
    final groupCtrl = TextEditingController(text: contact.groupName ?? '');
    showDialog<void>(
      context: ctx,
      builder:
          (ctx) => AlertDialog(
            title: const Text('编辑联系人'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '姓名',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: '邮箱',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: '电话',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: groupCtrl,
                    decoration: const InputDecoration(
                      labelText: '分组',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  try {
                    await apiUpdateContact(
                      id: contact.id,
                      name: nameCtrl.text,
                      email: emailCtrl.text,
                      phone: phoneCtrl.text.isEmpty ? null : phoneCtrl.text,
                      groupName: groupCtrl.text.isEmpty ? null : groupCtrl.text,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadContacts();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('更新失败，请重试')));
                    }
                  }
                },
                child: const Text('保存'),
              ),
            ],
          ),
    );
  }
}
