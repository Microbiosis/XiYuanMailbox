# XiYuan Mailbox v3.1 规划

> **已归档**（2026-12-12）：记录 v3.1 版本的开发规划，该规划已被后续版本取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[CHANGELOG.md](../../CHANGELOG.md)

> 汐源邮箱 - 潮汐之源，连接无限

**版本**: 3.1.0  
**代号**: Ocean  
**目标**: 提升扩展性和用户体验

---

## 版本概述

v3.1 重点关注**扩展性**和**用户体验**的提升，主要新增：

1. **插件系统** - 允许用户和第三方开发者扩展功能
2. **主题编辑器** - 可视化主题定制
3. **高级搜索语法** - 更强大的邮件搜索能力
4. **邮件模板** - 支持创建和管理邮件模板
5. **拼写检查** - 提升邮件撰写体验

---

## 功能详情

### 1. 插件系统

#### 设计目标
- 安全沙箱隔离
- 热插拔支持
- 统一的插件 API

#### 插件类型
| 类型 | 说明 | 示例 |
|------|------|------|
| `filter` | 邮件过滤器插件 | 反垃圾邮件、内容过滤 |
| `auth` | 认证插件 | 双因素认证、单点登录 |
| `storage` | 存储后端插件 | 云存储集成 |
| `ui` | UI 扩展插件 | 自定义侧边栏、工具栏 |
| `protocol` | 协议插件 | 自定义邮件协议 |

#### 插件结构
```
plugins/
├── manifest.toml        # 插件清单
├── main.lua            # 插件入口
├── api/                # API 模块
├── assets/             # 资源文件
└── locales/            # 国际化
```

#### 插件清单 (manifest.toml)
```toml
[plugin]
id = "com.xiyuan.spell-check"
name = "Spell Checker"
version = "1.0.0"
author = "XiYuan Team"
description = "Integrated spell checking"

[plugin.dependencies]
xiyuan = ">=3.1.0"

[plugin.permissions]
network = false
file_system = "sandboxed"
```

#### 插件 API
```lua
-- xiyan.plugin.api
local api = {
    -- 邮件操作
    mail = {
        get = function(id) end,
        send = function(mail) end,
        move = function(id, folder) end,
        delete = function(id) end,
    },
    
    -- 账户操作
    account = {
        list = function() end,
        get = function(id) end,
    },
    
    -- UI 操作
    ui = {
        add_toolbar_button = function(btn) end,
        add_sidebar_item = function(item) end,
        show_notification = function(msg) end,
    },
    
    -- 事件订阅
    events = {
        on_mail_received = function(cb) end,
        on_mail_sent = function(cb) end,
        on_account_changed = function(cb) end,
    },
}
```

---

### 2. 主题编辑器

#### 设计目标
- 可视化编辑界面
- 实时预览
- 导出/导入主题
- 分享主题

#### 主题结构
```toml
[theme]
id = "custom-moonlight"
name = "My Moonlight"
version = "1.0.0"
parent = "moonlight"  # 继承基础主题

[colors]
primary = "#4A90D9"
background = "#1a1a2e"
foreground = "#eaeaea"
accent = "#F4A261"

[fonts]
ui = "Inter, 14px"
mono = "JetBrains Mono, 13px"

[effects]
animations = true
blur = true
shadows = true
```

#### 编辑器功能
| 功能 | 说明 |
|------|------|
| 颜色选择器 | 可视化颜色选择 |
| 字体预览 | 实时字体预览 |
| 变量编辑 | 编辑 CSS 变量 |
| 导入/导出 | JSON/TOML 格式 |
| 主题市场 | 分享和下载主题 |

---

### 3. 高级搜索语法

#### 搜索操作符
| 操作符 | 说明 | 示例 |
|--------|------|------|
| `from:` | 发件人 | `from:john@example.com` |
| `to:` | 收件人 | `to:support` |
| `subject:` | 主题 | `subject:"项目更新"` |
| `body:` | 正文 | `body:report` |
| `has:attachment` | 附件 | `from:boss has:attachment` |
| `is:read` | 已读 | `is:read is:important` |
| `after:` | 日期之后 | `after:2024/01/01` |
| `before:` | 日期之前 | `before:2024/12/31` |
| `larger:` | 大小大于 | `larger:5MB` |
| `smaller:` | 大小小于 | `smaller:1MB` |
| `-` | 排除 | `from:spam -subject:广告` |
| `()` | 分组 | `(from:john OR from:jane)` |

#### 搜索 API
```lua
-- 高级搜索
local results = mail.search({
    from = "boss@",
    subject = "report",
    after = "2024/01/01",
    has_attachment = true,
    unread = true,
})

-- 保存搜索
local saved = search.save({
    name = "Weekly Reports",
    query = "from:boss subject:report",
})

-- 搜索建议
local suggestions = search.suggest("from:b")
-- 返回: ["boss@company.com", "boyfriend@", "boss@example.org"]
```

---

### 4. 邮件模板系统

#### 模板结构
```toml
[template]
id = "weekly-report"
name = "周报"
category = "work"
variables = ["week", "tasks", "next_week"]

[template.content]
subject = "第 {{ week }} 周工作总结"
body = """
您好，

本周工作完成情况：
{{ tasks }}

下周工作计划：
{{ next_week }}

谢谢！
"""
```

#### 模板功能
| 功能 | 说明 |
|------|------|
| 变量替换 | `{{ variable }}` |
| 条件渲染 | `{{#if condition}}...{{/if}}` |
| 循环渲染 | `{{#each items}}...{{/each}}` |
| 格式化 | 日期、数字格式化 |
| 快捷片段 | 常用文本片段 |

---

### 5. 拼写检查

#### 功能特性
| 特性 | 说明 |
|------|------|
| 多语言 | 中文、英文、日文等 |
| 实时检查 | 输入时标记错误 |
| 建议补全 | 提供修正建议 |
| 词典管理 | 添加自定义词汇 |
| 离线支持 | 本地词典 |

#### 实现方案
- 使用 [Hunspell](https://hunspell.github.io/) 词典格式
- 提供 Lua FFI 接口调用
- 支持自定义词典导入

---

## 技术实现

### 目录结构
```
src/xiyan/
├── plugin/              # 插件系统
│   ├── XiYuanPlugin.lua
│   ├── XiYuanPluginManager.lua
│   ├── XiYuanPluginSandbox.lua
│   └── api/
├── theme/               # 主题系统
│   ├── XiYuanThemeEditor.lua
│   └── XiYuanThemeValidator.lua
├── search/              # 搜索系统
│   ├── XiYuanSearchParser.lua
│   ├── XiYuanSearchEngine.lua
│   └── XiYuanSearchIndex.lua
├── template/            # 模板系统
│   ├── XiYuanTemplate.lua
│   └── XiYuanTemplateEngine.lua
└── spell/               # 拼写检查
    ├── XiYuanSpellChecker.lua
    └── XiYuanDictionary.lua
```

### 依赖项
```toml
[dependencies]
# 新增
hunspell-lua = "1.0"    # 拼写检查
lpeg = "1.0"            # 搜索语法解析
luasignal = "1.0"       # 事件系统

# 已有
lua = "5.5"
luasocket = "3.0"
luasec = "1.0"
luasql = "3.0"
```

---

## 开发计划

### Phase 1: 插件系统 (2 周)
- [ ] 插件管理器
- [ ] 沙箱隔离
- [ ] 基础 API
- [ ] 插件市场

### Phase 2: 主题编辑器 (2 周)
- [ ] 主题数据结构
- [ ] 可视化编辑器
- [ ] 实时预览
- [ ] 导入/导出

### Phase 3: 高级搜索 (1 周)
- [ ] 搜索语法解析器
- [ ] 搜索索引
- [ ] 搜索建议
- [ ] 保存搜索

### Phase 4: 模板系统 (1 周)
- [ ] 模板引擎
- [ ] 变量系统
- [ ] 快捷片段
- [ ] 模板管理

### Phase 5: 拼写检查 (1 周)
- [ ] 词典管理
- [ ] 检查引擎
- [ ] UI 集成
- [ ] 自定义词典

### Phase 6: 测试与文档 (1 周)
- [x] 单元测试
- [x] 集成测试
- [x] 用户文档
- [x] API 文档

### Phase 7: 插件市场 (1 周)
- [x] XiYuanPluginMarket - 插件市场核心
- [x] XiYuanPluginStore - 插件商店客户端
- [x] XiYuanPluginRegistry - 本地插件注册表
- [x] 在线插件发现与安装
- [x] 插件评分与评论
- [x] 插件更新检查

---

## 兼容性

### 向后兼容
- v3.0 主题完全兼容
- v3.0 配置完全兼容
- v3.0 插件 API 兼容

### 数据库迁移
- 新增 `plugins` 表
- 新增 `templates` 表
- 新增 `custom_dictionary` 表

---

## 里程碑

| 里程碑 | 日期 | 内容 | 状态 |
|--------|------|------|------|
| M1 | Week 1 | 插件系统核心 | ✅ 已完成 |
| M2 | Week 2 | 插件市场 | ❌ 未开始 |
| M3 | Week 3 | 主题编辑器 | ✅ 已完成 |
| M4 | Week 4 | 搜索增强 | ✅ 已完成 |
| M5 | Week 5 | 模板系统 | ✅ 已完成 |
| M6 | Week 6 | 拼写检查 | ✅ 已完成 |
| M7 | Week 7 | 测试与文档 | ✅ 已完成 |
| M8 | Week 8 | v3.1.0 正式发布 | ✅ 已完成 |
| M9 | Week 9 | 插件市场 | ✅ 已完成 |

---

## Phase 6 完成详情

### 测试统计
| 模块 | 测试数 | 状态 |
|------|--------|------|
| XiYuanConfig | 11 | ✅ |
| XiYuanPaths | 37 | ✅ |
| XiYuanStrings | 51 | ✅ |
| XiYuanUtils | 27 | ✅ |
| XiYuanBase64 | 22 | ✅ |
| XiYuanPlugin | 18 | ✅ |
| XiYuanSearch | 34 | ✅ |
| XiYuanSpellChecker | 72 | ✅ |
| XiYuanTemplate | 115 | ✅ |
| XiYuanTheme | 34 | ✅ |
| **总计** | **421+** | **✅ 100%** |

### 关键修复
- XiYuanCLI: 添加 test_mode/non_interactive 支持非阻塞测试
- XiYuanTemplate: 修复 clone() 方法
- XiYuanTemplateEngine: 添加自定义分隔符支持 (<% %>)
- XiYuanSpellChecker: 修复 MODE 常量、check_words()、数字处理

### 新增文件
- 76 个源码文件 (src/)
- 13 个测试文件 (tests/)

### Phase 7 完成详情

#### 插件市场模块
| 模块 | 功能 |
|------|------|
| XiYuanPluginMarket | 插件发现、安装、更新、评分 |
| XiYuanPluginStore | 用户界面和操作接口 |
| XiYuanPluginRegistry | 本地插件元数据管理 |

#### 新增文件
- `src/xiyan/market/XiYuanPluginMarket.lua`
- `src/xiyan/market/XiYuanPluginStore.lua`
- `src/xiyan/market/XiYuanPluginRegistry.lua`
- `tests/unit/market/test_market.lua`

#### 测试统计
| 模块 | 测试数 | 状态 |
|------|--------|------|
| XiYuanPluginRegistry | 12 | ✅ |
| XiYuanPluginMarket | 8 | ✅ |
| XiYuanPluginStore | 13 | ✅ |
| **总计** | **33** | **✅ 100%** |

---

## 风险与备选方案

| 风险 | 影响 | 备选方案 |
|------|------|----------|
| 插件安全隔离 | 高 | 简化权限模型，限制网络访问 |
| 主题编辑器性能 | 中 | 使用 Canvas 替代 DOM |
| 搜索语法复杂度 | 中 | 分阶段实现，先支持基础语法 |
| 词典大小 | 低 | 提供可选词典下载 |

---

*最后更新: 2026年5月*
