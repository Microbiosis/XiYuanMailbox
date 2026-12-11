/// 权限标签 + 权限图标/配色
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../tokens/design_tokens.dart';

class PermissionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const PermissionChip({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  /// 按权限名自动构建 chip
  factory PermissionChip.forPermission(String perm) => PermissionChip(
    label: perm,
    icon: permissionIcon(perm),
    color: permissionColor(perm),
  );

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 12, color: color)),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

IconData permissionIcon(String perm) {
  if (perm.contains('network')) return LucideIcons.wifi;
  if (perm.contains('vault')) return LucideIcons.keyRound;
  if (perm.contains('mail.read') || perm.contains('mail.write')) {
    return LucideIcons.mail;
  }
  if (perm.contains('mail.send')) return LucideIcons.send;
  if (perm.contains('file')) return LucideIcons.folder;
  return LucideIcons.checkCircle;
}

Color permissionColor(String perm) {
  if (perm.contains('network') ||
      perm.contains('vault.write') ||
      perm.contains('mail.send')) {
    return AppColors.warning;
  }
  return AppColors.gray500;
}
