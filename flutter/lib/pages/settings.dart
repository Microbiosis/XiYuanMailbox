/// 设置页面

import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          _section('账户', [
            ListTile(leading: const Icon(Icons.person), title: const Text('账户管理'), onTap: () {}),
            ListTile(leading: const Icon(Icons.key), title: const Text('安全与加密'), subtitle: const Text('E2EE · PGP · TLS'), onTap: () {}),
          ]),
          _section('外观', [
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode),
              title: const Text('深色模式'),
              value: Theme.of(context).brightness == Brightness.dark,
              onChanged: (_) {},
            ),
          ]),
          _section('关于', [
            const ListTile(
              leading: Icon(Icons.info),
              title: Text('XiYuan Mailbox'),
              subtitle: Text('V3.4.0 "Coral"\nRust 宿主机 · Lua 5.5 · Flutter'),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue)),
        ),
        ...children,
        const Divider(),
      ],
    );
  }
}
