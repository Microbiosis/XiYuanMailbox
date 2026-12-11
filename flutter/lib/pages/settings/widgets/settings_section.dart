/// 设置分区小标题容器
library;

import 'package:flutter/material.dart';

import '../../../tokens/design_tokens.dart';

class SettingsSection extends StatelessWidget {
  final bool compact;
  final String title;
  final List<Widget> children;

  const SettingsSection({
    super.key,
    required this.compact,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final edgePad = compact ? 8.0 : 16.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edgePad, 16, edgePad, 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ),
        ...children,
        const Divider(),
      ],
    );
  }
}
