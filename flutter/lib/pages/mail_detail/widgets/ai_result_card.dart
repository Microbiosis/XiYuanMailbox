/// AI 摘要/翻译结果卡片（含加载态）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

class AiResultCard extends StatelessWidget {
  final bool loading;
  final String? action;
  final String? result;
  final VoidCallback onClose;

  const AiResultCard({
    super.key,
    required this.loading,
    required this.action,
    required this.result,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (loading) {
      return Card(
        color: scheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Text('AI 正在${action ?? ""}...'),
            ],
          ),
        ),
      );
    }

    if (result == null) return const SizedBox.shrink();

    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.sparkles, size: 16, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  'AI ${action ?? ""}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: scheme.primary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 16),
                  onPressed: onClose,
                  tooltip: '关闭',
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              result!,
              style: const TextStyle(fontSize: 14, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
