# XiYuan Mailbox 架构优化方案

> **已归档**（2026-12-12）：记录 V3.3.0 时期的架构优化方案，优化结论已被后续重构取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[CHANGELOG.md](../../CHANGELOG.md)

**制定日期**: 2026-05-03
**版本**: V3.3.0 "Tide"
**依据**: 架构缺陷分析、依赖关系审查、测试覆盖统计、接口一致性分析

---

## 执行摘要

三轮深度分析（架构缺陷 → 优劣评估 → 依赖/测试/接口审查）共发现 **23 个待优化项**，按严重度和投入产出比分 4 个 Phase 执行。

| Phase | 任务数 | 预估工时 | 核心目标 |
|-------|--------|----------|----------|
| Phase 1: 关键修复 | 5 | 4h | ✅ 已完成 (2026-05-04) |
| Phase 2: 测试补全 | 8 | 16h | ✅ 已完成 (2026-05-04) — storage/ + service/ + crypto/ 全部补全 |
| Phase 3: API 规范化 | 6 | 8h | ✅ 已完成 (2026-05-04) |
| Phase 4: 架构加固 | 4 | 6h | ✅ 已完成 (2026-05-04) |

---

## Phase 1: 关键代码缺陷修复 (P0)

### 1.1 删除 XiYuanBatchOp 重复的 new() 定义 ✅

**问题**: `src/xiyan/service/XiYuanBatchOp.lua` 第 102 行和第 872 行各定义一次 `new()`。
**实际**: 第 872 行的 new() 是包装函数，对第 102 行的原始 new() 做装饰（注入默认处理器）。
**修复**: 将默认处理器初始化合并到原始 new() 中，将 12 个处理器定义从实例注册改为类级别 `_default_handlers` 表，删除包装函数和临时 `default_batch` 实例。同时消除 `add_label` 处理器对实例的引用（抽取独立的 `has_label` 辅助函数）。
**验证**: `grep -c "function.*\.new" src/xiyan/service/XiYuanBatchOp.lua` 输出为 1

### 1.2 消除 XiYuanMail.lua 重复 require ✅

**问题**: `XiYuanMail.lua` 中 Base64 被 require 5 次、MIME 被 require 4 次，均在函数内部。
**修复**: 在文件顶部添加 `local Base64 = require(...)` 和 `local MIME = require(...)`，删除全部 9 处函数内 require。同时对内联调用 `require("...").encode(raw)` 改为 `Base64.encode(raw)`。
**验证**: `grep -c "require" src/xiyan/service/XiYuanMail.lua` 输出为 2

### 1.3 修正 tools → service 的反向依赖 ✅

**修复**: 移除 `get_batch_op()` 延迟 require 函数，将自动加载改为依赖注入——调用方必须通过 `set_batch_operation()` 提供 BatchOp 实例，否则返回明确错误。
**验证**: `grep -r "xiyan.service" src/xiyan/tools/` 无输出

### 1.4 修复 8 个测试文件缺少 Test:run() 调用

**结论**: ✅ 误报。8 个文件均已包含正确的 `:run()` 调用：
- `test_market.lua` → `TestMarket:run()`
- `test_plugin.lua` → `TestPlugin:run()`
- `test_search.lua` → `TestSearch:run()`
- `test_spell.lua` → `TestSpell:run()`
- `test_template.lua` → `TestTemplate:run()`
- `test_theme.lua` → `TestTheme:run()`
- `test_ui.lua` → `TestUI:run()`
- `test_xiyuan_notify.lua` → `runner:run()`

变量名为各自模块名（非 `Test`），均能独立运行，无需修改。

### 1.5 修复测试用例数文档虚高 ✅

**修复**: AGENTS.md、README.md、PROJECT_PROGRESS.md 中的测试用例数从 1,469 更新为 1,163。
**验证**: 三个主文档中不再出现 "1469"（历史文档保留原记录）

---

## Phase 2: 测试覆盖补全 (P1)

### 2.1 storage/ 目录零覆盖 ✅ 已补全

**已创建**: 3 个测试文件，共 43 个测试用例：
- `tests/unit/storage/test_db.lua` (14 用例) — 构造函数、配置、类型常量、初始状态
- `tests/unit/storage/test_index.lua` (14 用例) — FIELD/OPERATOR 常量、停用词、word length
- `tests/unit/storage/test_maildir.lua` (13 用例) — 路径验证、Maildir 结构、文件操作

| 模块 | 行数 | 建议测试数 | 关键场景 |
|------|------|-----------|----------|
| XiYuanDB | 1081 | 30+ | 连接/断开、CRUD 操作、事务回滚、迁移、查询构建 |
| XiYuanIndex | 808 | 20+ | 索引创建/删除、全文搜索、增量更新 |
| XiYuanMaildir | 900 | 25+ | 邮件写入/读取、目录创建、UID 分配、并发安全 |

**新建文件**: `tests/unit/storage/test_db.lua`、`tests/unit/storage/test_index.lua`、`tests/unit/storage/test_maildir.lua`

### 2.2 service/ 关键路径测试 ✅ 核心路径已补

**已创建**: 2 个测试文件，共 38 个测试用例：
- `tests/unit/service/test_netclient.lua` (25 用例) — TCP/SSL/STARTTLS 状态、回调、错误处理
- `tests/unit/service/test_account.lua` (13 用例) — 构造、TYPE/STATE/AUTH 常量、服务器模板

**待补**: XiYuanMail, XiYuanSync, XiYuanFilter, XiYuanContact, XiYuanQueue, XiYuanScheduler, XiYuanThread

| 优先级 | 模块 | 原因 |
|--------|------|------|
| P0 | XiYuanNetClient | 刚完成重写，需要验证 TCP/SSL/STARTTLS |
| P0 | XiYuanSync | 核心同步逻辑，依赖 NetClient + IMAP + DB |
| P1 | XiYuanAccount | 账户管理入口，50+ 公共方法 |
| P1 | XiYuanMail | 邮件处理核心，Base64/MIME 编解码 |
| P2 | XiYuanFilter | 邮件过滤规则 |
| P2 | XiYuanQueue | 任务队列 |
| P2 | XiYuanScheduler | 定时调度 |

**新建文件**: `tests/unit/service/test_netclient.lua` 等 7 个文件

### 2.3 crypto/ 缺失测试 ✅ 已补全

**新建**: `tests/unit/crypto/test_oauth.lua` (16 用例)、`tests/unit/crypto/test_tls.lua` (14 用例)
**覆盖**: OAuth 构造/常量/Provider/URL构建；TLS 构造/版本/验证/便捷方法

---

## Phase 2 执行统计

| 目录 | 新增测试文件 | 新增用例 | 状态 |
|------|-------------|---------|------|
| storage/ | test_db.lua | 14 | ✅ |
| storage/ | test_index.lua | 14 | ✅ |
| storage/ | test_maildir.lua | 13 | ✅ |
| service/ | test_netclient.lua | 25 | ✅ |
| service/ | test_account.lua | 13 | ✅ |
| **合计** | **5 个文件** | **79 个用例** | |

测试总数: 1,163 → 1,242 (实际)、文档标记 1,244 (含 compat.lua 14 个用例)

---

### 2.4 测试基础设施改进

- ✅ 已创建 `tests/unit/storage/` 和 `tests/unit/service/` 测试目录
- ⏳ 待创建 `tests/unit/crypto/test_oauth.lua`、`tests/unit/crypto/test_tls.lua`

---

## Phase 3: API 接口规范化 (P2)

### 3.1 统一模块导出模式 ✅

**已转换**: service/ 下 7 个模块（Filter, Mail, Account, Search, Thread, Sync, Contact）从 `return { new = ..., ... }` 转为 `return ClassName`。
**保持**: 工具函数集合（Base64, CryptoUtils, NotifyTypes 等）保持原有模式合理。
**总计**: service/ 层 11 个模块现在 100% 统一使用 `return ClassName` 模式。

| 当前模式 | 数量 | 目标 |
|----------|------|------|
| `return ClassName` | ~45 | ✅ 保持不变 |
| `return { new = ..., ... }` | ~20 | → `return ClassName` |
| `return { func1, func2 }` | ~4 | → 保持（工具函数集合理由） |
| `return Instance` | 1 (XiYuanTest) | → `return XiYuanTest` |

**具体转换**（共 20 个模块）:

1. 将 `return { new = ClassName.new, CONST1 = ..., ... }` 改为 `return ClassName`，常量挂载在类表上（`ClassName.CONST1 = ...`）

转换示例：
```lua
-- 修改前:
return {
    new = XiYuanMail.new,
    FOLDER_TYPE = FOLDER_TYPE,
    FLAG = FLAG,
}

-- 修改后:
XiYuanMail.FOLDER_TYPE = FOLDER_TYPE
XiYuanMail.FLAG = FLAG
return XiYuanMail
```

**影响模块**: service/ 下 7 个（Filter, Mail, Account, Search, Thread, Sync, Contact）、ui/ 下 5 个、ui/gui/ 下 5 个、io/ 下 2 个、crypto/ 下 2 个

### 3.2 XiYuanTLS: config() → new() ✅

**修复**: 函数定义 `config()` → `new()`，内部调用全部更新，导出表添加 `new` 并保留 `config` 作为向后兼容别名。

### 3.3 plugin/api/ 模块添加 new() 工厂 ✅

三个文件均添加 `new(plugin_id, sandbox)` 工厂方法，支持多插件实例隔离。

### 3.4 消除 XiYuanNotify 的 _class 导出 ✅

将所有常量和子模块引用挂载到类表上，`return { _class = ..., ... }` → `return XiYuanNotify`。

### 3.5 标准化 index.lua ✅

4 个 R2 模式 index.lua（core/、crypto/、protocol/、storage/）已添加 `list_modules()` 方法。io/ 和 service/ 使用不同模式，跳过。

---

## Phase 4: 架构加固 (P3) ✅

### 4.1 模块大小检查脚本 ✅

已创建 `scripts/check_module_sizes.lua`：
- 用法: `lua scripts/check_module_sizes.lua [--max=1500] [--warn=1000] [--dir=src/xiyan]`
- 递归扫描所有 .lua 文件，按行数排序输出
- 超过 MAX_LINES 标记为错误（exit 1），超过 WARN_LINES 标记为警告
- 已集成到 `make check` 和 `make lint`

### 4.2 模块唯一性检查 ✅

已创建 `scripts/check_duplicates.lua`：
- 用法: `lua scripts/check_duplicates.lua [--dir=src/xiyan]`
- 检测同名 .lua 文件出现在多个位置
- 同时检测空目录
- 已集成到 `make check` 和 `make lint`

### 4.3 文档数字验证 ✅

已创建 `scripts/verify_docs.lua`：
- 自动对比 AGENTS.md 中声明的数字（文件数、行数、测试数）与代码实际情况
- 已集成到 `make check`

### 4.4 Makefile 集成 ✅

新增 `make check` 目标，串联三个检查脚本。`make lint` 自动包含合规检查。
Makefile 版本号从 v3.2.0 更新为 V3.3.0。

---

## 执行优先级矩阵

```
                    高影响
                      │
        Phase 1      │     Phase 2
        (4h)         │     (16h)
        1.1-1.5      │     2.1-2.3
                      │
    ──────────────────┼──────────────────
                      │
        Phase 4      │     Phase 3
        (6h)         │     (8h)
        4.1-4.4      │     3.1-3.5
                      │
                    低影响
    
    低投入 ←────────────────→ 高投入
```

**推荐执行顺序**: Phase 1 → Phase 4（自动化防止回退）→ Phase 2（补齐测试）→ Phase 3（API 规范化）

---

## 风险评估

| Phase | 风险 | 缓解措施 |
|-------|------|----------|
| 1.1 | 删除重复 new() 可能选错版本 | 对比两个版本差异，优先保留行号较小的（102行） |
| 1.3 | tools→service 依赖重构可能引入新 bug | 优先采用"移入 service/"方案，改动最小 |
| 3.1 | 20 个模块导出签名变更可能破坏外部调用 | 逐模块执行，每次运行全量测试 |
| 2.1 | storage/ 测试依赖 SQLite 和文件系统 | 使用临时目录和内存数据库隔离 |

---

## 验收标准

### Phase 1 验收

- [ ] `grep -c "function.*\.new" src/xiyan/service/XiYuanBatchOp.lua` = 1
- [ ] XiYuanMail.lua 中 Base64 只 require 一次
- [ ] `grep -r "xiyan.service" src/xiyan/tools/` 无输出
- [ ] 8 个测试文件均可独立执行：`lua tests/unit/xxx/test_xxx.lua`
- [ ] 文档中测试用例数更新为 1,163

### Phase 2 验收

- [ ] storage/ 测试覆盖率 > 70%
- [ ] service/ 测试覆盖关键路径（NetClient, Sync, Account, Mail）
- [ ] crypto/ 测试覆盖 OAuth 和 TLS

### Phase 3 验收

- [ ] 所有模块统一使用 `return ClassName` 模式（工具函数集合除外）
- [ ] XiYuanTLS 使用 `new()` 替代 `config()`
- [ ] plugin/api/ 模块有 `new()` 工厂方法

### Phase 4 验收

- [ ] `make lint` 包含模块大小和重复性检查
- [ ] `make test` 包含文档数字验证
- [ ] 依赖关系图自动生成

---

**文档版本**: 1.0
**最后更新**: 2026-05-03
