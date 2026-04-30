# 汐源邮箱补丁目录

本目录已废弃，所有补丁已整合到主线代码。

## 整合记录

| 补丁名称 | 目标模块 | 功能说明 |
|---------|---------|---------|
| xiyuan_patch_idle_reconnect | `src/protocol/xiyuan_imap/idle.lua` | IMAP IDLE 断线重连 |
| xiyuan_patch_event_listener | `src/xiyuan/xiyuan_event/listener.lua` | 事件监听器内存泄漏修复 |
| xiyuan_patch_config_merge | `src/xiyuan/xiyuan_config/merger.lua` | 配置热重载深度合并 |
| xiyuan_patch_search_escape | `src/service/xiyuan_search/escape.lua` | 搜索特殊字符转义 |
| xiyuan_patch_archive | `src/service/xiyuan_mailbox/archive.lua` | 邮件归档服务 |
| xiyuan_patch_signature | `src/service/xiyuan_signature/` | 多签名管理 |
| xiyuan_patch_filter | `src/service/xiyuan_search/filter.lua` | 邮件过滤引擎 |
| xiyuan_patch_markdown | `src/ui/xiyuan_markdown/editor.lua` | Markdown 编辑器 |
| xiyuan_patch_oauth_sync | `src/protocol/xiyuan_oauth/` | OAuth 令牌同步 |
| xiyuan_patch_attachment_viewer | `src/service/xiyuan_attachment/viewer.lua` | 附件预览服务 |

## Phase 18 整合说明

Phase 18 完成了所有补丁到主线的整合工作：

- **整合日期**: 2025-04-30
- **整合补丁数**: 10 个
- **新增模块**: 17 个文件
- **更新模块**: 4 个文件

### 整合的主要功能

1. **IMAP IDLE 支持** - `xiyuan_imap/idle.lua`
   - 自动心跳检测
   - 断线自动重连
   - 可配置重试策略

2. **事件监听器管理** - `xiyuan_event/listener.lua`
   - 生命周期管理
   - 内存泄漏防护
   - 自动清理机制

3. **配置深度合并** - `xiyuan_config/merger.lua`
   - 嵌套配置合并
   - 回滚支持
   - 热重载

4. **搜索转义处理** - `xiyuan_search/escape.lua`
   - IMAP 特殊字符转义
   - 正则表达式安全
   - SQL/HTML 转义

5. **邮件归档服务** - `xiyuan_mailbox/archive.lua`
   - 规则引擎
   - 批量归档
   - 预设规则

6. **多签名管理** - `xiyuan_signature/`
   - 签名管理器
   - 编辑器
   - 模板支持

7. **附件预览** - `xiyuan_attachment/viewer.lua`
   - 30+ 格式支持
   - 语法高亮
   - 格式化预览

8. **Markdown 编辑器** - `xiyuan_markdown/editor.lua`
   - 实时预览
   - 工具栏
   - 快捷键支持
