/// 插件图标名 → Lucide IconData 映射
library;

import 'package:flutter/widgets.dart';
import 'package:lucide_icons/lucide_icons.dart';

IconData pluginIcon(String? iconName) {
  if (iconName == null) return LucideIcons.puzzle;
  const map = <String, IconData>{
    'languages': LucideIcons.languages,
    'sparkles': LucideIcons.sparkles,
    'shield': LucideIcons.shield,
    'translate': LucideIcons.languages,
    'summarize': LucideIcons.fileText,
    'tag': LucideIcons.tag,
    'archive': LucideIcons.archive,
    'star': LucideIcons.star,
    'bookmark': LucideIcons.bookmark,
    'lock': LucideIcons.lock,
    'search': LucideIcons.search,
    'zap': LucideIcons.zap,
  };
  return map[iconName] ?? LucideIcons.puzzle;
}
