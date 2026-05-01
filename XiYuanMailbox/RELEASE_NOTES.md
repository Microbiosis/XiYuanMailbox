# XiYuan Mailbox v3.2.0 "Stellar" 发布说明

**发布日期**: 2026-05-01  
**代号**: Stellar (星辰)  
**版本**: 3.2.0

---

## 重要更新

### 通知系统 (Phase 6)

全新通知架构，支持多渠道推送：

- **XiYuanNotify** - 统一通知管理器
- 桌面通知 (libnotify/Dunst/KDE/GNOME/macOS/Windows)
- 声音通知
- 徽章通知
- 免打扰模式

**支持通知类型**:
- `NEW_MAIL` - 新邮件
- `REPLY` - 回复通知
- `FORWARD` - 转发通知
- `MENTION` - @提及
- `IMPORTANT` - 重要邮件
- `SCHEDULED` - 定时提醒
- `SYNC_COMPLETE/SYNC_ERROR` - 同步状态
- `QUOTA_WARNING` - 配额警告
- `SECURITY_ALERT` - 安全警报

### 批处理与调度系统 (Phase 3)

高效的批量操作和定时任务：

- **XiYuanBatchOp** - 批量操作引擎，支持并发控制和自动重试
- **XiYuanScheduler** - 任务调度器，支持 cron 表达式和延迟执行
- **XiYuanQueue** - 优先级队列，支持 FIFO/LIFO/优先级三种模式

### 数据分析与清理 (Phase 4)

智能邮件管理：

- **XiYuanAnalyzer** - 邮件统计分析，支持趋势分析和异常检测
- **XiYuanQuota** - 配额管理，支持配额预警和使用报表
- **XiYuanCleanupWizard** - 清理向导，智能清理建议

灵活的邮件模板引擎：

- **XiYuanTemplate** - 模板数据模型
- **XiYuanTemplateEngine** - 模板渲染引擎

**模板语法**:
```handlebars
{{name}}, 您好！

{{#if vip}}
  感谢您的惠顾，我们会提供专属服务。
{{else}}
  欢迎再次光临。
{{/if}}
```

### 拼写检查 (Phase 5)

智能拼写检查：

- **XiYuanDictionary** - 多语言词典 (en_US, zh_CN, ja_JP, ko_KR)
- **XiYuanSpellChecker** - 拼写检查器

**检查模式**:
- `NORMAL` - 普通检查
- `STRICT` - 严格检查
- `RELAXED` - 宽松检查

### 测试框架 (Phase 6)

高质量代码保证：

- **XiYuanTest** - Lua 5.5 原生测试框架
- **421+ 单元测试，100% 通过率**
- 支持 Mock 框架
- 覆盖核心模块、扩展模块、UI 组件

---

## 依赖要求

| 组件 | 最低版本 |
|------|----------|
| Lua | 5.5 |
| OpenSSL | 1.1.0 |
| SQLite | 3.30 |

---

## 升级指南

### 从 v3.0 升级

v3.1.0 完全兼容 v3.0：
- 主题格式不变
- 配置文件兼容
- 插件 API 向后兼容

### 新增数据库表

```sql
CREATE TABLE IF NOT EXISTS plugins (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    version TEXT,
    enabled INTEGER DEFAULT 1
);

CREATE TABLE IF NOT EXISTS templates (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    content TEXT
);

CREATE TABLE IF NOT EXISTS custom_dictionary (
    word TEXT PRIMARY KEY,
    language TEXT
);
```

---

## 已知问题

暂无已知问题。

---

## 下载

- 源码: 待发布
- 文档: 待发布

---

## 致谢

感谢所有参与 v3.1.0 开发的团队成员和社区贡献者。

---

*XiYuan Mailbox Team*  
*2026年5月*


## Phase 12: 国际化与本地化

全面的国际化支持：

- **XiYuanI18n** - 国际化核心模块
  - 多语言支持 (zh_CN, en_US, ja_JP 等)
  - 翻译管理和回退机制
  - 复数形式处理
  - 参数替换

- **XiYuanLocale** - 本地化工具
  - 地区感知格式化
  - 数字、货币、日期、时间格式化
  - 电话号码格式化
  - 字节大小格式化

**支持地区**: CN, TW, HK, US, GB, JP, KR, DE, FR, ES, RU, BR

