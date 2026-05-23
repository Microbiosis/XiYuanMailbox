# XiYuan Mailbox AGENTS.md

XiYuan Mailbox 开发规范与项目状态文档。

**领域术语表**: [CONTEXT.md](./CONTEXT.md)
**架构决策记录**: [docs/adr/](./docs/adr/)
**架构设计**: [docs/archive/ARCHITECTURE_DESIGN_V3.4.md](./docs/archive/ARCHITECTURE_DESIGN_V3.4.md)
**项目环境快照**: [docs/archive/ENVIRONMENT_SNAPSHOT.md](./docs/archive/ENVIRONMENT_SNAPSHOT.md)
**项目进度报告**: [docs/PROJECT_PROGRESS.md](./docs/PROJECT_PROGRESS.md)
**修复完善方案**: [docs/archive/FIX_PLAN.md](./docs/archive/FIX_PLAN.md)
**V3.5.0 开发规划**: [PLAN.md](./PLAN.md)
**架构优化方案**: [docs/archive/OPTIMIZATION_PLAN.md](./docs/archive/OPTIMIZATION_PLAN.md)
**跨平台兼容性方案**: [docs/archive/CROSS_PLATFORM_PLAN.md](./docs/archive/CROSS_PLATFORM_PLAN.md)

---

## 第一章：项目概述

### 1.1 项目信息

| 属性 | 值 |
|------|-----|
| 项目名称 | XiYuan Mailbox (汐源邮箱) |
| 版本 | V3.5.2 "Pearl" |
| 编程语言 | Rust (宿主机) + Lua 5.5 (逻辑层) + Flutter (UI) |
| Lua 代码行数 | ~35,000 |
| Rust 代码行数 | ~18,000 |
| Lua 源文件数 | 113 |
| Rust 源文件数 | 69（含 webdav/mime/spell/crypto/e2ee/rule/offline/cleanup/storage/platform/api 子模块） |
| 测试文件数 | 27 (Lua) + ~184 (Rust) |
| 测试用例数 | 95 (Rust) + 26 (Flutter) + 36 文件 (Lua) |
| CI 门禁 | 9 个 Job (fmt/clippy/test/audit/cross-compile/coverage) |
| ADR 数量 | 2 (docs/adr/) |

### 1.2 项目结构

```
XiYuanMailbox/
├── rust/              # Rust 宿主机源码
│   ├── Cargo.toml     # Rust 项目配置 (xiyuan-core 3.5.0)
│   ├── rust-toolchain.toml
│   └── src/           # 66 个 .rs 源文件
│       ├── api/       # flutter_rust_bridge API
│       ├── crypto/    # E2EE 密钥管理
│       ├── e2ee/      # E2EE 协议
│       ├── mime/      # MIME 编解码
│       ├── spell/     # 拼写检查
│       ├── rule/      # 规则引擎
│       ├── offline/   # 离线队列
│       ├── cleanup/   # 清理向导
│       ├── webdav/    # WebDAV 同步
│       ├── storage/   # redb + tantivy
│       └── platform/  # 跨平台抽象
├── src/xiyan/         # Lua 逻辑层源码 (125 个文件)
│   ├── cache/         # 缓存模块
│   ├── core/          # 核心模块
│   ├── crypto/        # 加密模块
│   ├── i18n/          # 国际化
│   ├── io/            # 输入输出
│   ├── market/        # 市场模块
│   ├── optimize/      # 优化模块
│   ├── org/           # 组织模块
│   ├── platform/      # 平台模块
│   ├── plugin/        # 插件系统
│   ├── protocol/      # 协议模块
│   ├── qa/            # 质量保证
│   ├── search/        # 搜索模块
│   ├── service/       # 服务模块
│   ├── storage/       # 存储模块
│   ├── template/      # 模板模块
│   ├── test/          # 测试框架
│   ├── tools/         # 工具模块
│   └── ui/            # 用户界面
├── flutter/           # Flutter UI (Dart)
├── tests/             # 测试目录 (36 个 Lua 测试文件)
├── docs/              # 文档目录 (30+ 文档 + 2 ADR)
├── config/            # 配置目录
├── themes/            # 主题目录 (7 套)
├── plugins/           # 插件目录
├── scripts/           # 开发脚本 (17 个)
├── locale/            # 语言文件
└── assets/            # 资源目录
```

---

## 第二章：项目约束（硬性规则）

### 2.1 代码规范约束

#### 2.1.1 模块命名约束

| 约束 | 说明 | 违规示例 | 正确示例 |
|------|------|----------|----------|
| 禁止重复模块 | 同名模块只能存在一个位置 | ui/XiYuanCLI.lua + ui/cli/XiYuanCLI.lua | 仅保留一个 |
| 禁止占位文件 | 不能存在空模块或 10 行以内的简化版 | XiYuanCLI.lua (70行) | 删除或合并 |
| 模块名唯一性 | basename 必须唯一 | XiYuanCache.lua 出现 2 次 | 仅保留一个 |

#### 2.1.2 测试约束

| 约束 | 说明 |
|------|------|
| 测试必须执行 | 所有 test_*.lua 必须包含 `Test:run()` 调用 |
| 测试结果必须真实 | 文档中标记的通过数必须与实际运行结果一致 |
| 禁止虚假标记 | 不得标记"通过"但实际未执行的测试 |

#### 2.1.3 文档约束

| 约束 | 说明 |
|------|------|
| 禁止虚构链接 | 不得在文档中添加不存在的 URL、论坛、文档链接 |
| 日期必须准确 | 文档中的日期必须与实际操作时间一致 |
| 进度必须真实 | 文档中的进度必须与实际实现情况一致 |

### 2.2 环境约束

| 约束 | 值 | 说明 |
|------|-----|------|
| Rust 版本 | 1.89 | rust-toolchain.toml 锁定 |
| Lua 版本 | 5.5 | Lua 5.5 由 mlua 0.11.6 内嵌 |
| 宿主机 | Rust (mlua + tokio) | Rust 为唯一宿主机，入口 main.rs |
| 包管理器 | Cargo | Rust 依赖管理 |
| 跨平台编译 | cargo-zigbuild + Zig 0.14 | 7 个目标架构 |
| 支持平台 | Linux, macOS, Windows 10/11, Android | 跨平台支持 |

### 2.3 Windows 平台支持

| 功能 | 状态 | 说明 |
|------|------|------|
| XiYuanPlatformWindows | ✅ | Windows 平台实现 |
| Windows 通知 | ✅ | Toast 通知支持 |
| 注册表操作 | ✅ | 注册表读写 |
| PowerShell 集成 | ✅ | 命令执行 |
| 快捷方式 | ✅ | 桌面快捷方式 |

详见 [docs/WINDOWS.md](docs/WINDOWS.md)

### 2.4 文件约束

| 约束 | 说明 |
|------|------|
| 禁止编译产物提交 | *.luac, *.out 等编译产物不得提交到仓库 |
| 禁止错误输出文件 | nul, error.log 等错误输出文件必须删除 |
| 禁止空目录 | 已删除模块的目录必须同步删除 |

### 2.5 跨平台约束

| 约束 | 说明 | 违规示例 | 正确示例 |
|------|------|----------|----------|
| 禁止裸 os.execute | 文件系统操作必须通过 `package.config` 或 `XiYuanPaths` 分支 | `os.execute("mkdir -p /tmp/x")` | `if sep == "\\" then os.execute('mkdir ...') else os.execute('mkdir -p ...') end` |
| 禁止裸 io.popen("uname") | OS 检测必须委托 `XiYuanPlatform._detect_platform()` 或添加 nil 保护 | `io.popen("uname"):read("*l")` | `local h = io.popen("uname"); if h then ... end` |
| 禁止硬编码平台路径 | 系统路径（临时目录、配置目录等）必须通过 `XiYuanPaths` 获取 | `"C:\\Windows\\Temp"` | `XiYuanPaths.temp_dir()` |
| 禁止 Unix 重定向在 Windows 命令上 | `2>/dev/null` 在 Windows cmd.exe 中无效 | `os.execute(cmd .. " 2>/dev/null")` | 根据 `package.config` 选择 `2>/dev/null` 或 `2>NUL` |
| 禁止 `MACOS = "\r"` | macOS (OS X+) 换行符是 `\n` | `EOL.MACOS = "\r"` | `EOL.MACOS = "\n"` |

> **参考**: [跨平台兼容性方案](docs/archive/CROSS_PLATFORM_PLAN.md) | [平台支持矩阵](docs/PLATFORM_MATRIX.md)

---

## 第三章：模块开发规范

### 3.1 模块结构规范

```lua
--- 模块名称.lua - 模块简短描述
-- @module XiYuanModule
-- @release V3.5.0

-- 模块代码

return {
    new = Module.new,
    -- 导出的常量和方法
}
```

### 3.2 模块目录规范

| 模块类型 | 存放目录 | 示例 |
|----------|----------|------|
| UI 模块 | ui/ | XiYuanNotify, XiYuanTUI |
| 服务模块 | service/ | XiYuanSync, XiYuanBatch |
| 协议模块 | protocol/ | XiYuanIMAP, XiYuanSMTP |
| 加密模块 | crypto/ | XiYuanE2EE, XiYuanPGP |
| 存储模块 | storage/ | XiYuanDB, XiYuanMaildir |
| 缓存模块 | cache/ | XiYuanCache |
| 离线适配层 | offline/ | 桥接到 Rust offline 模块 |
| 搜索模块 | search/ | XiYuanSearchEngine |
| 组织模块 | org/ | XiYuanSmartFolder, XiYuanTag, XiYuanTagManager |
| 国际化 | i18n/ | XiYuanI18n |
| 输入输出 | io/ | XiYuanImporter, XiYuanExporter |
| 平台适配 | platform/ | XiYuanPlatform |
| 插件系统 | plugin/ | XiYuanPluginManager |
| 插件市场 | market/ | XiYuanPluginMarket |
| 性能优化 | optimize/ | XiYuanBatchOptimizer |
| 模板引擎 | template/ | XiYuanTemplateEngine |
| 质量保证 | qa/ | XiYuanTestRunner |
| 工具模块 | tools/ | XiYuanAnalyzer, XiYuanCryptoUtils |
| 测试框架 | test/ | XiYuanTest |
| Rust 宿主 | rust/src/ | MIME, Spell, Crypto, E2EE, Rule, Offline, Cleanup, WebDAV, Storage, Platform |

### 3.3 模块大小规范

| 规范 | 最大行数 | 说明 |
|------|----------|------|
| 推荐大小 | < 1000 行 | 单个模块不超过 1000 行 |
| 警告阈值 | 1000-1500 行 | 建议拆分 |
| 必须拆分 | > 1500 行 | 必须按功能拆分 |

### 3.3.1 警告模块处理记录

| 模块 | 原行数 | 子模块 | 子目录 | 新行数 | 状态 | 日期 |
|------|--------|--------|--------|--------|------|------|
| XiYuanNotifyCore.lua | 1109 | XiYuanNotifyTemplates.lua | ui/ | 1008 | 已完成 | V3.3.0 |
| XiYuanKey.lua | 1091 | XiYuanCryptoUtils.lua | tools/ | 919 | 已完成 | V3.3.0 |
| XiYuanMIME.lua | 1037 | XiYuanMIMEBuilder.lua | protocol/ | 872 | 已完成 | V3.3.0 |
| XiYuanStrings.lua | 1121 | XiYuanStringsUtils.lua | tools/ | 1244 | 已完成 | V3.3.0 |

> 注：XiYuanStrings.lua 合并后行数增加是因为保留了完整实现。剩余 4 个警告模块（XiYuanPaths, XiYuanTUI, XiYuanAccount, XiYuanI18n）超出阈值较小（14-56 行），拆分复杂度高、收益有限，暂保留。

### 3.4 职责划分规范

| 模块类型 | 职责范围 |
|----------|----------|
| 主入口模块 | 工厂方法、常量导出、方法代理 |
| 核心模块 | 业务逻辑、数据处理、算法实现 |
| 类型模块 | 常量定义、配置默认值、枚举类型 |
| 平台模块 | 平台相关实现、后端适配 |
| 测试模块 | 单元测试、集成测试 |

### 3.5 代码注释规范

> **规范文档**: [docs/CODE_COMMENT_SPEC.md](./docs/CODE_COMMENT_SPEC.md)

#### 3.5.1 注释覆盖率目标

| 指标 | 目标 | 说明 |
|------|------|------|
| 模块头部注释 | 100% | 所有 .lua 文件必须有完整头部 |
| 公开函数注释 | 100% | 所有公开 API 必须 LDoc 注释 |
| 私有函数注释 | 100% | 所有内部函数必须有注释 |
| 双语注释 | 关键位置 | 模块/函数/参数中英双语 |

#### 3.5.2 注释格式要求

```lua
--[[
    ModuleName.lua - 模块描述 @en Module description
    @module ModuleName
    @release V3.3.0
]]

--- 函数描述 @en Function description
--- @param param type 描述 @en description
--- @return type 描述 @en description
function ModuleName.func(param)
    -- 实现注释 @en implementation comment
end
```

#### 3.5.3 LDoc 标签标准

| 标签 | 用途 | 示例 |
|------|------|------|
| `@module` | 模块定义 | `@module XiYuanStrings` |
| `@release` | 发布版本 | `@release V3.3.0` |
| `@function` | 函数定义 | `@function Module.method` |
| `@param` | 参数说明 | `@param name type desc @en desc` |
| `@return` | 返回值 | `@return boolean desc @en desc` |
| `@raise` | 异常 | `@raise error when invalid` |
| `@field` | 字段说明 | `@field name type desc` |
| `@type` | 类型定义 | `@type MyClass` |
| `@see` | 引用 | `@see OtherModule.func` |
| `@usage` | 使用示例 | `@usage Module.func()` |
| `@local` | 私有标记 | `@local` |

#### 3.5.4 注释覆盖率验收

| 验收项 | 目标 | 当前 |
|--------|------|------|
| 模块头部注释 | 100% | 100% |
| 函数 LDoc 注释 | 100% | ~98% |
| 双语注释（@en） | 100% | **100%** |
| 批次完成 | P0-P5 | 全部完成 |
| >50% 模块数 | 22 | **22** (100%) |

> 详见：[docs/CODE_COMMENT_SPEC.md](./docs/CODE_COMMENT_SPEC.md)

#### 3.5.5 CI 集成

已创建 pre-commit hook 自动检查覆盖率：

```bash
# 安装 pre-commit hook
cp scripts/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# 手动检查覆盖率
lua scripts/check_coverage.lua --min=50 --verbose
```

---

## 第四章：测试规范

### 4.1 测试文件规范

```lua
-- test_module.lua - 模块测试
local Test = require("xiyan.test.XiYuanTest")

local TestModule = Test.new("Module")

function TestModule:test_example()
    -- 测试代码
    assert_true(condition)
end

TestModule:run()  -- 必须调用
return TestModule
```

### 4.2 测试覆盖规范

| 模块类型 | 最低覆盖率 | 推荐覆盖率 |
|----------|------------|------------|
| 核心模块 | 80% | 90% |
| 服务模块 | 70% | 85% |
| UI 模块 | 60% | 80% |
| 工具模块 | 70% | 85% |

### 4.3 测试运行规范

```bash
# 运行单个测试
lua tests/unit/<module>/test_<module>.lua

# 运行所有测试
make test

# 运行带覆盖率的测试
make coverage
```

---

## 第五章：文档规范

### 5.1 文档目录结构

```
docs/
├── README.md           # 文档索引
├── API.md             # API 文档
├── CHANGELOG.md       # 变更日志（根目录）
├── DEVELOPMENT_HISTORY.md  # 开发历史
├── PROTOCOL_DESIGN.md # 协议设计
├── archive/           # 历史文档归档
├── BUILD_ENVIRONMENT.md    # 编译环境
├── PROJECT_PROGRESS.md     # 项目进度
├── XiYuanNotify_REFACTORING.md  # 重构记录
└── V*.md              # 版本规划文档
```

### 5.2 文档命名规范

| 文档类型 | 命名格式 | 示例 |
|----------|----------|------|
| 版本规划 | V*.md | V3.0.md, V3.1.md |
| 版本进度 | *Progress*.md | XiYuanProgress_v3.0.md |
| 重构记录 | *Refactoring*.md | XiYuanNotify_REFACTORING.md |
| 环境快照 | docs/archive/*Snapshot*.md | 历史归档文档 |
| 修复方案 | docs/archive/FIX*.md | 历史归档文档 |

### 5.3 文档更新规范

| 触发条件 | 更新文档 |
|----------|----------|
| 代码变更 > 100 行 | CHANGELOG.md, DEVELOPMENT_HISTORY.md |
| 新增模块 | API.md, CHANGELOG.md |
| 重构模块 | 重构记录文档, AGENTS.md |
| 环境变更 | ENVIRONMENT_SNAPSHOT.md |
| 编译变更 | BUILD_ENVIRONMENT.md |
| 进度变更 | PROJECT_PROGRESS.md |

---

## 第六章：版本管理规范

### 6.1 版本号规范

| 格式 | 说明 | 示例 |
|------|------|------|
| 主版本.次版本.补丁 | 主.次.补丁 | 3.3.0 |
| 版本代号 | Codename | Tide |

### 6.2 版本代号

| 版本 | 代号 | 含义 |
|------|------|------|
| 3.0.x | Ocean | 海洋 — 初始 7 层架构 |
| 3.1.x | Moonlight | 月光 — 插件系统 + 测试框架 |
| 3.2.x | Stellar | 星辰 — 批量操作 + 离线同步 |
| 3.3.x | Tide | 潮汐 — 跨平台 + 真协议栈 |
| 3.4.x | Coral | 珊瑚 — Rust 化宿主机 (C 扩展移除) |
| 3.5.x | Pearl | 珍珠 — Lua→Rust 模块批量迁移, Flutter 全链路 |

### 6.3 提交信息规范

```
<类型>(<范围>): <描述>

[可选正文]

[可选页脚]
```

**类型**:
- feat: 新功能
- fix: 修复 bug
- docs: 文档变更
- style: 代码格式
- refactor: 重构
- test: 测试变更
- chore: 构建/工具变更

---

## 第七章：当前问题记录

### 7.1 P0: 重复模块（已完成）

| 模块 | 删除文件 | 保留文件 | 状态 |
|------|----------|----------|------|
| XiYuanCLI | ui/XiYuanCLI.lua | ui/cli/XiYuanCLI.lua | ✅ 已清理 |
| XiYuanCache | storage/XiYuanCache.lua | cache/XiYuanCache.lua | ✅ 已清理 |
| XiYuanGUI | ui/XiYuanGUI.lua | ui/gui/XiYuanGUI.lua | ✅ 已清理 |
| XiYuanTUI | ui/tui/XiYuanTUI.lua | ui/XiYuanTUI.lua | ✅ 已清理 |
| XiYuanTheme | theme/XiYuanTheme.lua | ui/XiYuanTheme.lua | ✅ 已清理 |
| XiYuanStringsUtils | tools/XiYuanStringsUtils.lua | core/XiYuanStrings.lua | ✅ 已清理 |
| XiYuanKey._hex_to_bytes | (行 874-881) | (行 788-795) | ✅ 已去重 |
| XiYuanEvent | core/XiYuanEvent.lua | ui/gui/XiYuanEvent.lua | ✅ 已重命名 |

**已完成**: 超大模块拆分 (XiYuanGUI, XiYuanTemplateEngine, XiYuanIMAP, XiYuanCLI)
**说明**: core/XiYuanEvent 重命名为 XiYuanEventBus.lua 以避免与 ui/gui/XiYuanEvent.lua 命名冲突

### 7.2 P1: 缺失模块（已完成）

| 模块 | 位置 | 说明 | 状态 |
|------|------|------|------|
| XiYuanMboxParser | io/ | MBOX 邮箱格式解析器 | ✅ 已实现 |
| XiYuanEMLParser | io/ | EML 单邮件格式解析器 | ✅ 已实现 |

### 7.3 P2: 测试优化（已完成）

| 问题 | 状态 |
|------|------|
| 测试失败 | ✅ 全部修复 |
| 测试跳过 | ✅ 无跳过 |
| 测试通过 | ✅ 1274/1274 |

### 7.4 架构分层（7层设计）

按照 XiYuanPlan_v3.0.md 定义的7层架构：

| 层级 | 名称 | 目录 | 职责 |
|------|------|------|------|
| L1 | Presentation Layer | ui/, plugin/, flutter/ | 用户界面和插件系统 |
| L2 | Business Layer | service/ | 账户、邮件、联系人、同步等业务逻辑 |
| L3 | Protocol Layer | protocol/ | IMAP、SMTP、POP3、MIME 等邮件协议 |
| L4 | Storage Layer | storage/, cache/ | 数据持久化和缓存 |
| L5 | Crypto Layer | crypto/ | 加密、签名、认证等安全功能 |
| L6 | Foundation Layer | core/, io/, tools/ | 工具、配置、日志、事件等基础设施 |
| L7 | Rust Host Layer | rust/src/ | 性能关键模块 (MIME/Spell/Crypto/Rule/WebDAV) |

详见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

### 7.5 架构缺陷修复记录 (V3.3.0 修复批次)

| 编号 | 缺陷 | 修复方式 | 状态 | 日期 |
|------|------|----------|------|------|
| P0-1 | XiYuanEventBus 改名未更新 core/index.lua 与 init.lua | 更新 require 路径 | ✅ 已修复 | 2026-05-03 |
| P0-2 | XiYuanPluginManager 引用不存在的 xiyan.utils 路径 | 修正为 xiyan.core.XiYuanConfig | ✅ 已修复 | 2026-05-03 |
| P1-3 | theme/ 死目录 | 删除目录 | ✅ 已清理 | 2026-05-03 |
| P1-4 | XiYuanKey / XiYuanKeyManager 重复 | 合并至 XiYuanKeyManager，删除 XiYuanKey.lua | ✅ 已合并 | 2026-05-03 |
| P1-5 | Notify 系统碎片化 (5文件) | XiYuanNotifyCore 合并至 XiYuanNotify | ✅ 已合并 | 2026-05-03 |
| A1-1 | XiYuanNetClient 是假实现 (假 socket) | 重写接入 ext.bindings.socket + TLS | ✅ 已修复 | 2026-05-03 |
| A1-2 | 协议层使用独立错误格式 (三套错误系统) | 统一 create_error 使用 XiYuanError | ✅ 已修复 | 2026-05-03 |
| A1-3 | Protocol.sleep 使用 CPU 忙等待 | 改用 socket.select + 协程 yield | ✅ 已修复 | 2026-05-03 |
| A1-4 | EventBus pause/resume 未生效 | emit() 添加 self._paused 检查 | ✅ 已修复 | 2026-05-03 |
| A1-5 | EventBus once 处理器清理逻辑改进 | 先收集后清理，pcall 之外执行 | ✅ 已修复 | 2026-05-03 |
| A1-6 | init.lua 中的 _G_xiyuan 全局可变状态 | 移除全局状态表 | ✅ 已修复 | 2026-05-03 |
| A1-7 | XiYuanConfig DEFAULTS 版本号为 3.1.0 | 更新为 3.3.0 | ✅ 已修复 | 2026-05-03 |
| A1-8 | bindings.lua socket_connect 返回布尔值 | 修正为返回 socket 对象 | ✅ 已修复 | 2026-05-03 |
| A1-9 | C socket 扩展缺少 fileno() 方法 | 添加 fileno() C 函数 | ✅ 已修复 | 2026-05-03 |

**修复后项目状态**:
- 模块数: 123
- 代码行数: 69,292
- XiYuanNetClient 现已接入真实 C socket/TLS 扩展
- 协议层错误对象已统一为 XiYuanError 实例
- EventBus pause/resume 现已生效
- 文档统计数据已与代码实际情况对齐

---

## 第八章：开发工作流

### 8.1 开发流程

```
1. 需求分析 → 2. 设计 → 3. 实现 → 4. 测试 → 5. 文档 → 6. 提交
```

### 8.2 代码审查清单

- [ ] 模块命名符合规范
- [ ] 无重复模块
- [ ] 测试覆盖达标
- [ ] 测试全部通过
- [ ] 文档已更新
- [ ] 无编译产物
- [ ] 无虚构链接

### 8.3 提交前检查

```bash
# 1. 运行测试
make test

# 2. 检查编译
luac -p src/xiyan/**/*.lua

# 3. 检查重复模块
find src -name "*.lua" ! -name "index.lua" -exec basename {} \; | sort | uniq -c | awk '$1 > 1'

# 4. 检查编译产物
find . -name "*.out" -o -name "*.luac" -o -name "nul"

# 5. 检查空目录
find src/xiyan -type d -empty
```

---

## 第九章：参考文档

| 文档 | 说明 |
|------|------|
| CHANGELOG.md | 完整变更日志 |
| docs/DEVELOPMENT_HISTORY.md | 开发历史记录 |
| docs/PROJECT_PROGRESS.md | 项目真实进度 |
| docs/archive/FIX_PLAN.md | 修复完善方案（已归档） |
| docs/API.md | API 接口文档 |
| docs/XiYuanNotify_REFACTORING.md | 通知系统重构记录 |
| docs/COMPLIANCE_CHECK_REPORT.md | 合规性检查报告 |
| docs/CODE_DUPLICATION_REPORT.md | 代码重复分析报告 |

---

## 第十章：合规性检查

### 10.1 检查摘要

| 检查项 | 结果 | 合规率 |
|--------|------|--------|
| 模块命名约束 | ✅ 通过 | 100% |
| 测试约束 | ✅ 通过 | 100% |
| 文档约束 | ✅ 通过 | 100% |
| 文件约束 | ✅ 通过 | 100% |
| 模块大小规范 | ⚠️ 警告 | 少量模块接近阈值 |

**整体合规率**: 95%

### 10.2 最近检查记录

| 日期 | 检查类型 | 发现问题 | 已修复 |
|------|----------|----------|--------|
| 2026-05-22 | 文档同步更新 | README/AGENTS/API 版本号对齐至 V3.5.0 | ✅ |
| 2026-05-14 | 架构决策 | ADR-0001, ADR-0002 已记录 | ✅ |
| 2026-05-03 | 架构缺陷修复 | 9 个问题 | 9 个 |
| 2026-05-03 | 全面检查 | 8 个问题 | 8 个 |
| 2026-05-02 | 重复模块 | 7 个问题 | 7 个 |

---

**最后更新**: 2026-05-22 CST

---

## Agent skills

### Issue tracker

议题和 PRD 通过 GitHub Issues 管理，使用 `gh` CLI 操作。详见 `docs/agents/issue-tracker.md`。

### Triage labels

使用自定义标签映射：`needs-triage` / `needs-info` / `ready-for-XiYuan` / `ready-for-mingwei` / `wontfix`。详见 `docs/agents/triage-labels.md`。

### Domain docs

单一上下文布局 — `CONTEXT.md` + `docs/adr/` 位于仓库根目录。详见 `docs/agents/domain.md`。
