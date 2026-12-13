/// Sentinel 锁定顶部横幅
///
/// 响应式显示当前活跃的安全锁定状态。
/// 桌面端：NavigationRail 上方全宽横幅
/// 移动端：Scaffold 顶部 MaterialBanner
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/sentinel_service.dart';

/// Sentinel 状态横幅组件
class SentinelBanner extends StatelessWidget {
  const SentinelBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SentinelService>(
      builder: (context, service, _) {
        final locks = service.activeLocks;
        if (locks.isEmpty) return const SizedBox.shrink();

        // 仅显示最近的一条（避免多条横幅堆叠占用过多空间）
        final lock = locks.first;
        final message = sentinelLockMessage(
          lock.action,
          lock.target,
          lock.remainingSeconds,
        );

        return MaterialBanner(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          leading: Icon(
            LucideIcons.shieldAlert,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
          content: Text(
            message,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
              fontWeight: FontWeight.w500,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => service.dismissLock(lock.id),
              child: Text(
                '了解',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

///  Sentinel 小型状态指示器（用于紧凑空间，如 AppBar 或标题栏）
class SentinelCompactIndicator extends StatelessWidget {
  const SentinelCompactIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SentinelService>(
      builder: (context, service, _) {
        if (!service.hasActiveLock) return const SizedBox.shrink();

        return Tooltip(
          message: '安全锁定已激活',
          child: IconButton(
            icon: Icon(
              LucideIcons.shieldAlert,
              color: Theme.of(context).colorScheme.error,
            ),
            onPressed: () {
              // 点击可展开详细横幅（由父组件控制）
              _showSentinelDetails(context, service);
            },
          ),
        );
      },
    );
  }

  void _showSentinelDetails(BuildContext context, SentinelService service) {
    showModalBottomSheet<void>(
      context: context,
      builder:
          (_) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('安全锁定状态', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ...service.activeLocks.map(
                  (lock) => ListTile(
                    leading: Icon(
                      LucideIcons.lock,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: Text(sentinelActionLabel(lock.action)),
                    subtitle: Text(
                      '${lock.target} · 剩余 ${lock.remainingSeconds ~/ 60} 分钟',
                    ),
                    trailing: TextButton(
                      onPressed: () => service.dismissLock(lock.id),
                      child: const Text('忽略'),
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }
}
