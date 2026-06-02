/// AI 服务层 — 三维分类：信任等级 × 传输协议 × 隐私保护
library;

import '../bridge/api/ai.dart';

class AiService {
  /// 配置 AI 后端（自动探测协议 + 自动判定信任等级）
  static Future<AiBackendInfo> setup({
    required String endpoint,
    String? apiKey,
    String? model,
  }) => apiAiSetup(endpoint: endpoint, apiKey: apiKey, model: model);

  /// 确认隐私风险（selfhost/cloud 等级需要）
  static Future<bool> confirmPrivacy() => apiAiConfirmPrivacy();

  /// 获取 AI 状态
  static Future<AiStatus> status() => apiAiStatus();

  /// 检查是否可用（已配置且隐私已确认）
  static Future<bool> isAvailable() => apiAiIsAvailable();

  /// 通用对话
  static Future<String> chat(
    String prompt, {
    String? systemPrompt,
    String? model,
  }) => apiAiChat(prompt: prompt, systemPrompt: systemPrompt, model: model);

  /// 邮件摘要
  static Future<String> summarize(String text) => apiAiSummarize(text: text);

  /// 邮件翻译
  static Future<String> translate(String text, {String? targetLang}) =>
      apiAiTranslate(text: text, targetLang: targetLang);

  /// AI 回复草稿
  static Future<String> replyDraft(String originalEmail, {String? tone}) =>
      apiAiReplyDraft(originalEmail: originalEmail, tone: tone);
}
