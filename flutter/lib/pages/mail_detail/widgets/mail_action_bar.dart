/// 邮件详情底部操作栏（回复/转发/摘要/翻译/插件功能键）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../bridge/api/models.dart';
import '../../../bridge/api/plugin_actions.dart';
import 'action_button.dart';
import 'plugin_icon.dart';

class MailActionBar extends StatelessWidget {
  final MailInfo mail;
  final List<PluginActionInfo> pluginActions;
  final String? pluginActionLoading;
  final bool aiLoading;
  final VoidCallback onReply;
  final VoidCallback onReplyAll;
  final VoidCallback onForward;
  final VoidCallback onSummarize;
  final VoidCallback onTranslate;
  final ValueChanged<PluginActionInfo> onPluginAction;

  const MailActionBar({
    super.key,
    required this.mail,
    required this.pluginActions,
    required this.pluginActionLoading,
    required this.aiLoading,
    required this.onReply,
    required this.onReplyAll,
    required this.onForward,
    required this.onSummarize,
    required this.onTranslate,
    required this.onPluginAction,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ActionButton(
                icon: LucideIcons.reply,
                label: '回复',
                onTap: onReply,
              ),
              const SizedBox(width: 8),
              ActionButton(
                icon: LucideIcons.replyAll,
                label: '全部回复',
                onTap: onReplyAll,
              ),
              const SizedBox(width: 8),
              ActionButton(
                icon: LucideIcons.forward,
                label: '转发',
                onTap: onForward,
              ),
              const SizedBox(width: 8),
              ActionButton(
                icon: LucideIcons.sparkles,
                label: '摘要',
                onTap: aiLoading ? () {} : onSummarize,
              ),
              const SizedBox(width: 8),
              ActionButton(
                icon: LucideIcons.languages,
                label: '翻译',
                onTap: aiLoading ? () {} : onTranslate,
              ),
              ...pluginActions.map(
                (action) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ActionButton(
                    icon: pluginIcon(action.icon),
                    label: action.label,
                    onTap:
                        pluginActionLoading != null
                            ? () {}
                            : () => onPluginAction(action),
                    loading:
                        pluginActionLoading ==
                        '${action.pluginId}:${action.actionId}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
