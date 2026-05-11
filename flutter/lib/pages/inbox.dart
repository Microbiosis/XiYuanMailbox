/// 收件箱页面 — 响应式布局
library;

import 'package:flutter/material.dart';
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
            icon: const Icon(Icons.contacts),
            tooltip: '联系人',
            onPressed: () => Navigator.pushNamed(context, '/contacts'),
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _showSearch(context),
          ),
          if (isMobile)
            IconButton(
              icon: const Icon(Icons.settings),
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
                    child: Text('错误: ${service.error}',
                        style: const TextStyle(color: Colors.red)))
                : MailList(
                    mails: service.inbox, onRefresh: () => service.loadInbox()),
      ),
      floatingActionButton: isMobile
          ? FloatingActionButton(
              onPressed: () => Navigator.pushNamed(context, '/compose'),
              child: const Icon(Icons.edit),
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

class _MailSearchDelegate extends SearchDelegate {
  final MailService _service;
  _MailSearchDelegate(this._service);

  @override
  List<Widget> buildActions(BuildContext context) => [
        IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
      ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => close(context, null),
      );

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildSearchResults(context);

  Widget _buildSearchResults(BuildContext context) {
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
