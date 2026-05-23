/// 收件箱页面 — 响应式布局
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/mail_service.dart';
import '../utils/breakpoints.dart';
import '../widgets/mail_list.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MailService>().loadInbox();
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<MailService>();
    final isMobile = Breakpoints.isMobile(context);
    final hPadding = Breakpoints.horizontalPadding(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('收件箱'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.contact),
            tooltip: '联系人',
            onPressed: () => Navigator.pushNamed(context, '/contacts'),
          ),
          IconButton(
            icon: const Icon(LucideIcons.search),
            tooltip: '搜索邮件',
            onPressed: () => _showSearch(context),
          ),
          if (isMobile)
            IconButton(
              icon: const Icon(LucideIcons.settings),
              onPressed: () => Navigator.pushNamed(context, '/settings'),
            ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: hPadding),
        child: service.loading
            ? const Center(child: CircularProgressIndicator())
            : service.error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.alertCircle,
                            size: 48,
                            color: Theme.of(context).colorScheme.error),
                        const SizedBox(height: 12),
                        Text('加载失败',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(service.error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.outline,
                                fontSize: 13)),
                        const SizedBox(height: 16),
                        FilledButton.tonalIcon(
                          onPressed: () => service.loadInbox(),
                          icon: const Icon(LucideIcons.refreshCw, size: 18),
                          label: const Text('重试'),
                        ),
                      ],
                    ),
                  )
                : MailList(
                    mails: service.inbox, onRefresh: () => service.loadInbox()),
      ),
      floatingActionButton: isMobile
          ? FloatingActionButton(
              onPressed: () => Navigator.pushNamed(context, '/compose'),
              tooltip: '写邮件',
              child: Semantics(
                label: '写新邮件',
                child: const Icon(LucideIcons.pencil),
              ),
            )
          : null,
    );
  }

  void _showSearch(BuildContext context) {
    showSearch(
      context: context,
      delegate: _MailSearchDelegate(context.read<MailService>()),
    );
  }
}

class _MailSearchDelegate extends SearchDelegate<String> {
  final MailService _service;
  _MailSearchDelegate(this._service);

  @override
  List<Widget> buildActions(BuildContext context) => [
        IconButton(icon: const Icon(LucideIcons.x), onPressed: () => query = ''),
      ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
        icon: const Icon(LucideIcons.arrowLeft),
        onPressed: () => close(context, ''),
      );

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults(context);

  Widget _buildSearchResults(BuildContext context) {
    if (query.isEmpty) {
      return const Center(child: Text('输入关键词搜索邮件'));
    }
    return FutureBuilder(
      future: _service.search(query),
      builder: (ctx, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final result = snapshot.data!;
        return MailList(mails: result.mails, onRefresh: () {});
      },
    );
  }
}
