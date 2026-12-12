# XiYuanNotify 模块拆分对比记录

> **已归档**（2026-12-12）：记录 2026-05-02 的 XiYuanNotify.lua 模块拆分过程，Lua 运行时已移除。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[CHANGELOG.md](../../CHANGELOG.md)

**拆分时间**: 2026-05-02
**版本**: V3.3.0 "Tide"

---

## 拆分概述

原 `XiYuanNotify.lua` 模块（1714 行）因职责混杂、难以维护，拆分为 4 个职责分明的子模块。

---

## 拆分前后对比

### 代码量对比

| 指标 | 拆分前 | 拆分后 | 变化 |
|------|--------|--------|------|
| 文件数量 | 1 | 4 | +3 |
| 代码总行数 | 1714 | 1987 | +273 |
| 平均每文件行数 | 1714 | 497 | -1217 |
| 最大文件行数 | 1714 | 1109 | -605 |
| 最小文件行数 | 1714 | 59 | -1655 |

### 功能完整性对比

| 功能 | 拆分前 | 拆分后 | 状态 |
|------|--------|--------|------|
| 通知发送 | ✅ | ✅ | 保留 |
| 桌面通知 | ✅ | ✅ | 保留 |
| 过滤逻辑 | ✅ | ✅ | 保留 |
| 聚合逻辑 | ✅ | ✅ | 保留 |
| 免打扰模式 | ✅ | ✅ | 保留 |
| 联系人管理 | ✅ | ✅ | 保留 |
| 事件系统 | ✅ | ✅ | 保留 |
| 统计功能 | ✅ | ✅ | 保留 |
| 类型定义 | ✅ | ✅ | 保留 |
| 配置常量 | ✅ | ✅ | 保留 |

---

## 模块结构

### 拆分前

```
XiYuanNotify.lua (1714行)
├── 1-200: 常量定义
├── 201-400: 通知发送核心
├── 401-600: 桌面通知实现
├── 601-800: 过滤与聚合逻辑
├── 801-1000: 免打扰与联系人
├── 1001-1200: 渠道处理
├── 1201-1400: 事件与统计
└── 1401-1714: 配置与运行状态
```

### 拆分后

```
XiYuanMailbox/
└── src/xiyan/ui/
    ├── XiYuanNotify.lua (59行)
    │   └── 主入口、工厂方法、模块导出
    │
    ├── XiYuanNotifyCore.lua (1109行)
    │   └── 核心业务逻辑
    │       - 通知发送
    │       - 过滤逻辑
    │       - 聚合逻辑
    │       - 渠道处理
    │       - 免打扰
    │       - 联系人
    │       - 事件系统
    │       - 统计
    │
    ├── XiYuanNotifyTypes.lua (278行)
    │   └── 类型定义
    │       - TYPE 常量
    │       - PRIORITY 常量
    │       - CHANNEL 常量
    │       - BACKEND 常量
    │       - TEMPLATE
    │       - DEFAULT_CONFIG
    │
    └── XiYuanNotifyDesktop.lua (541行)
        └── 桌面通知平台实现
            - 后端检测
            - 各平台通知
            - 声音播放
            - 徽章更新
```

---

## 详细对比

### XiYuanNotify.lua (主入口)

| 项目 | 拆分前 | 拆分后 |
|------|--------|--------|
| 行数 | 0 (合并在其他部分) | 59 |
| 职责 | N/A | 主入口、代理方法 |
| 新增 | - | 工厂方法 `new()` |
| 新增 | - | 模板方法 `from_template()` |

### XiYuanNotifyCore.lua (核心管理器)

| 项目 | 拆分前 | 拆分后 |
|------|--------|--------|
| 行数 | ~1000 | 1109 |
| 职责 | 混合 | 核心业务逻辑 |
| 方法数 | ~50 | ~60 |

**主要方法**:
- `notify()` - 发送通知
- `notify_new_mail()` - 新邮件通知
- `notify_success/error/warning/info()` - 快捷通知
- `notify_sync_complete/error()` - 同步通知
- `notify_send_complete/failed()` - 发送通知
- `notify_quota_warning()` - 配额警告
- `notify_security_alert()` - 安全警告
- `get_notifications()` - 获取通知列表
- `get_notification()` - 获取单个通知
- `mark_read()/mark_all_read()` - 标记已读
- `dismiss()/delete()/clear_all()` - 删除通知
- `set_dnd()` - 设置免打扰
- `enable_channel()/disable_channel()` - 渠道管理
- `add_contact()/is_contact()` - 联系人管理
- `on()` - 注册事件
- `get_stats()` - 获取统计
- `get_config()/update_config()` - 配置管理
- `start()/stop()/is_running()` - 运行状态

### XiYuanNotifyTypes.lua (类型定义)

| 项目 | 拆分前 | 拆分后 |
|------|--------|--------|
| 行数 | ~200 | 278 |
| 职责 | 混合 | 类型定义 |

**常量定义**:
```lua
TYPE = {
    INFO = "info",
    NEW_MAIL = "new_mail",
    REPLY = "reply",
    FORWARD = "forward",
    MENTION = "mention",
    IMPORTANT = "important",
    URGENT = "urgent",
    SCHEDULED = "scheduled",
    SYNC_COMPLETE = "sync_complete",
    SYNC_ERROR = "sync_error",
    SEND_COMPLETE = "send_complete",
    SEND_FAILED = "send_failed",
    QUOTA_WARNING = "quota_warning",
    SECURITY_ALERT = "security_alert",
}

PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    URGENT = 3,
}

CHANNEL = {
    DESKTOP = "desktop",
    SOUND = "sound",
    BADGE = "badge",
    EMAIL_NOTIFY = "email",
}

DND_PRESET = {
    OFF = "off",
    SLEEP = "sleep",
    MEETING = "meeting",
    FOCUS = "focus",
    CUSTOM = "custom",
}

AGGREGATION = {
    NONE = "none",
    SENDER = "sender",
    THREAD = "thread",
    TIME = "time",
}

BACKEND = {
    LIBNOTIFY = "libnotify",
    DUNST = "dunst",
    KDE_NOTIFY = "kde_notify",
    GNOME_NOTIFY = "gnome_notify",
    MACOS = "macos",
    WINDOWS = "windows",
    TERMINAL = "terminal",
}
```

### XiYuanNotifyDesktop.lua (桌面通知后端)

| 项目 | 拆分前 | 拆分后 |
|------|--------|--------|
| 行数 | ~400 | 541 |
| 职责 | 混合 | 桌面通知平台实现 |

**支持平台**:
- Linux: libnotify, dunst, KDE, GNOME
- macOS: osascript
- Windows: PowerShell
- Fallback: Terminal

---

## 测试覆盖

| 模块 | 测试文件 | 测试数 | 状态 |
|------|---------|--------|------|
| XiYuanNotify | test_xiyuan_notify.lua | 32 | ✅ 32/32 |

---

## 向后兼容性

### API 兼容性

| 原接口 | 拆分前 | 拆分后 | 兼容 |
|--------|--------|--------|------|
| `require("XiYuanNotify")` | ✅ | ✅ | ✅ |
| `M.new()` | ✅ | ✅ | ✅ |
| `M.TYPE.*` | ✅ | ✅ | ✅ |
| `M.PRIORITY.*` | ✅ | ✅ | ✅ |
| `M.CHANNEL.*` | ✅ | ✅ | ✅ |
| `M.BACKEND.*` | ✅ | ✅ | ✅ |
| `M.DND_PRESET.*` | ✅ | ✅ | ✅ |
| `M.AGGREGATION.*` | ✅ | ✅ | ✅ |
| `M.ICON.*` | ✅ | ✅ | ✅ |
| `M.TEMPLATE.*` | ✅ | ✅ | ✅ |
| `M.CATEGORY_RULES` | ✅ | ✅ | ✅ |
| `M.notify()` | ✅ | ✅ | ✅ |
| `M.notify_new_mail()` | ✅ | ✅ | ✅ |
| `M.notify_*()` | ✅ | ✅ | ✅ |
| `M.get_notifications()` | ✅ | ✅ | ✅ |
| `M.get_stats()` | ✅ | ✅ | ✅ |
| `M.set_dnd()` | ✅ | ✅ | ✅ |
| `M.on()` | ✅ | ✅ | ✅ |
| `M.start()/stop()` | ✅ | ✅ | ✅ |
| `M.from_template()` | N/A | ✅ | 新增 |

### 子模块访问

| 原接口 | 拆分前 | 拆分后 | 状态 |
|--------|--------|--------|------|
| `M.Core` | N/A | ✅ | 新增 |
| `M.Types` | N/A | ✅ | 新增 |
| `M.Desktop` | N/A | ✅ | 新增 |

---

## 改进点

### 1. 职责单一原则

| 拆分前 | 拆分后 |
|--------|--------|
| 单文件承担所有职责 | 每个模块职责单一 |
| 常量与逻辑混合 | 类型定义独立 |
| 平台代码与业务代码混合 | 平台代码独立 |

### 2. 可测试性

| 拆分前 | 拆分后 |
|--------|--------|
| 大模块难以测试 | 小模块易于测试 |
| 依赖关系复杂 | 依赖关系清晰 |
| Mock 困难 | Mock 简单 |

### 3. 可维护性

| 拆分前 | 拆分后 |
|--------|--------|
| 修改影响范围大 | 修改影响范围小 |
| 定位问题困难 | 问题定位容易 |
| 代码审查困难 | 代码审查简单 |

### 4. 可扩展性

| 拆分前 | 拆分后 |
|--------|--------|
| 新增后端需修改主文件 | 新增后端只需修改 Desktop |
| 新增类型需修改主文件 | 新增类型只需修改 Types |
| 新增功能需修改主文件 | 新增功能只需修改 Core |

### 5. 代码复用

| 拆分前 | 拆分后 |
|--------|--------|
| Types 常量难以复用 | Types 可被其他模块引用 |
| Desktop 难以独立使用 | Desktop 可独立使用 |

---

## 迁移指南

### 对于现有用户

无需任何迁移，API 完全兼容。

```lua
-- 旧代码（拆分前）
local notify = require("XiYuanNotify")
notify:notify({...})

-- 新代码（拆分后）
local notify = require("XiYuanNotify"):new()
notify:notify({...})
```

### 对于扩展用户

可以通过子模块直接访问：

```lua
local M = require("XiYuanNotify")

-- 访问子模块
local Core = M.Core
local Types = M.Types
local Desktop = M.Desktop

-- 访问常量
local TYPE = M.TYPE
local CHANNEL = M.CHANNEL
```

---

## 总结

| 指标 | 拆分前 | 拆分后 | 改善 |
|------|--------|--------|------|
| 代码组织 | 差 | 优秀 | ✅ |
| 职责划分 | 混杂 | 清晰 | ✅ |
| 可测试性 | 困难 | 容易 | ✅ |
| 可维护性 | 困难 | 容易 | ✅ |
| 可扩展性 | 困难 | 容易 | ✅ |
| API 兼容 | N/A | 完全兼容 | ✅ |

**结论**: 模块拆分在保持 API 完全兼容的前提下，显著提升了代码的组织性、可维护性和可扩展性。
