/// 风险等级徽章
library;

import 'package:flutter/material.dart';

import '../../../tokens/design_tokens.dart';

class RiskBadge extends StatelessWidget {
  final int level;

  const RiskBadge({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    final color =
        level <= 3
            ? AppColors.success
            : level <= 6
            ? AppColors.warning
            : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '风险 $level/10',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }
}
