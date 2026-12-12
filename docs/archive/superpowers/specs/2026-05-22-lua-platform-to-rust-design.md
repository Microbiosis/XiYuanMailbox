# Lua 跨平台层迁移至 Rust 设计规范

> **已归档**（2026-12-12）：「2026-05 的 Lua 跨平台层迁移至 Rust 设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)
> **路径变更**：文中 `docs/CROSS_PLATFORM_PLAN.md` 现已归档为 [`docs/archive/CROSS_PLATFORM_PLAN.md`](../../../archive/CROSS_PLATFORM_PLAN.md)。

**版本**: V1.0  
**日期**: 2026-05-22  
**关联**: CROSS_PLATFORM_PLAN.md, ARCHITECTURE.md V3.4.0

---

## 1. 问题陈述

### 1.1 现状

`src/xiyan/platform/` 目录包含 6 个文件（合计 ~1500 行 Lua 代码），负责跨平台抽象：

| 文件 | 行数 | 职责 |
|------|------|------|
| `XiYuanPlatform.lua` | 1219 | 核心：OS/架构检测、路径操作、文件操作、系统信息、桌面交互、Shell 命令 |
| `XiYuanPlatformWindows.lua` | 620 | Windows 特定：注册表、服务、进程、磁盘、快速启动 |
| `XiYuanPlatformMacOS.lua` | ~600 | macOS 特定：plist、系统信息、通知 |
| `XiYuanPlatformLinux.lua` | ~100 | Linux 特定：桌面环境检测 |
| `XiYuanPlatformAndroid.lua` | ~50 | Android 特定（骨架） |
| `XiYuanEnv.lua` | 183 | 启动时环境诊断 + 修复建议 |
| `index.lua` | 50 | 模块索引 + 延迟加载 |

### 1.2 核心问题

**所有平台功能通过 `os.execute()` 和 `io.popen()` 调用 shell 命令实现**，导致：

- **命令注入风险**：`string.format('mkdir -p "%s"', path)` 未对路径转义
- **跨平台碎片化**：每平台不同命令语法（`mkdir -p` vs `mkdir`，`rm -rf` vs `rmdir /s /q`）
- **错误处理弱**：`os.execute()` 仅返回退出码，无 stderr 信息
- **性能差**：每次操作 fork 子进程
- **CROSS_PLATFORM_PLAN.md 记录 20 个兼容性问题**，7 个 P0 阻断

### 1.3 Rust 侧已具备的能力

`rust/src/sys.rs`（151 行）已用 `std::fs`/`std::env` 实现了同名功能的子集（exists/is_dir/is_file/mkdir/remove/list_dir/file_size/file_mtime/cwd/home_dir/cpu_count/os_name/env/temp_dir），通过 `ext.sys.*` 暴露给 Lua。但 Lua 侧仍在使用 shell-based 实现。

---

## 2. 设计目标

1. **彻底消除 shell 命令调用**：所有平台功能通过 Rust stdlib + 平台条件编译实现
2. **零新增依赖**：不引入任何第三方 crate，保持项目最小依赖哲学
3. **模块化组织**：拆分 `sys.rs` 为 `platform/` 模块组，职责清晰
4. **不保留向后兼容**：旧 `ext.sys.*` API 一并移除，统一为 `ext.platform.*`
5. **Lua 侧保留薄封装**：仅保留 `XiYuanEnv.lua`（诊断）和精简的 `index.lua`（转发）

---

## 3. Rust 侧设计

### 3.1 模块结构

```
rust/src/platform/
├── mod.rs          — 入口：统一注册 ext.platform.* 所有子模块
├── fs.rs           — 文件系统操作
├── path.rs         — 路径工具
├── dirs.rs         — 系统标准目录
├── system.rs       — 系统信息
├── desktop.rs      — 桌面交互
└── env.rs          — 环境变量
```

### 3.2 函数清单

#### fs.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `exists(path)` | `fs_exists` | `Path::new(path).exists()` |
| `is_dir(path)` | `fs_is_dir` | `Path::new(path).is_dir()` |
| `is_file(path)` | `fs_is_file` | `Path::new(path).is_file()` |
| `mkdir(path, recursive)` | `fs_mkdir` | `std::fs::create_dir_all` |
| `remove(path)` | `fs_remove` | 自动区分文件/目录 |
| `list_dir(path)` | `fs_list_dir` | `std::fs::read_dir` → Lua table |
| `file_size(path)` | `fs_file_size` | `std::fs::metadata().len()` |
| `file_mtime(path)` | `fs_file_mtime` | `modified().duration_since(UNIX_EPOCH).as_secs()` |
| (无原方法) | `fs_cwd` | `std::env::current_dir()` |

#### path.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `normalize_path(path)` | `path_normalize` | 统一分隔符为 `/`，去重，去尾斜杠 |
| `join_path(...)` | `path_join` | 使用 `MAIN_SEPARATOR` 拼接 |
| `dirname(path)` | `path_dirname` | 返回父目录路径 |
| `basename(path)` | `path_basename` | 返回文件名部分 |
| `extension(path)` | `path_extension` | 返回扩展名（不含点） |
| `get_path_separator()` | `path_sep` | 返回 `"\\"` 或 `"/"` |
| `get_eol()` | `path_eol` | 返回 `"\r\n"` 或 `"\n"` |

#### dirs.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `get_home_dir()` | `dirs_home` | `HOME` / `USERPROFILE` 环境变量 |
| `get_app_data_dir()` | `dirs_data` | XDG 规范 / Win32 `APPDATA` / macOS `Library` |
| `get_config_dir()` | `dirs_config` | XDG 规范 / Win32 `APPDATA` / macOS `Preferences` |
| `get_cache_dir()` | `dirs_cache` | XDG 规范 / Win32 `LOCALAPPDATA` / macOS `Caches` |
| `get_temp_dir()` | `dirs_temp` | `std::env::temp_dir()` |
| `get_log_dir()` | `dirs_log` | 基于 data dir 派生 |

#### system.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `detect()` / `get_platform()` | `sys_os_name` | `std::env::consts::OS`（编译期常量） |
| `get_arch()` | `sys_arch` | `std::env::consts::ARCH`（编译期常量） |
| `is_64bit()` | `sys_is_64bit` | 指针位宽判断 |
| `get_arch_family()` | `sys_arch_family` | 从 ARCH 推导 x86/arm/riscv |
| `get_target_triple()` | `sys_target_triple` | `os-arch` 组合字符串 |
| `get_cpu_count()` | `sys_cpu_count` | `std::thread::available_parallelism()` |
| `get_total_memory()` | `sys_total_memory` | Linux: `/proc/meminfo`, macOS: `sysctl`, Windows: `wmic` |
| `get_username()` | `sys_username` | `USER` / `USERNAME` 环境变量 |
| `get_hostname()` | `sys_hostname` | `hostname` 命令输出 |
| `get_pid()` | `sys_pid` | `std::process::id()` |
| `get_version()` | `sys_os_version` | Linux: `/etc/os-release`, macOS: `sw_vers`, Windows: `ver` |
| `get_identifier()` | `sys_identifier` | `{os}-{arch}` |
| `get_display_name()` | `sys_display_name` | 首字母大写 OS 名 |

#### desktop.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `open_url(url)` | `desktop_open_url` | Linux: `xdg-open`, macOS: `open`, Windows: `cmd /c start` |
| `open_file_manager(path)` | `desktop_open_dir` | Linux: `xdg-open`, macOS: `open`, Windows: `explorer` |
| `open_terminal(cwd)` | `desktop_open_terminal` | Linux: `x-terminal-emulator`, macOS: `open -a Terminal`, Windows: `start cmd` |

均使用 `std::process::Command` 参数数组方式调用，杜绝命令注入。

#### env.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `getenv(name)` | `env_get` | `std::env::var(name)` — 不存在返回 nil |
| `setenv(name, value)` | `env_set` | `std::env::set_var(name, value)` — 当前进程 + 子进程 |

### 3.3 Lua 绑定注册

每个子模块实现 `pub fn create_module(lua: &Lua) -> LuaResult<Table>`，由 `mod.rs` 统一注册：

```rust
// mod.rs
pub fn register(lua: &Lua) -> LuaResult<()> {
    let platform = lua.create_table()?;
    platform.set("fs",      fs::create_module(lua)?)?;
    platform.set("path",    path::create_module(lua)?)?;
    platform.set("dirs",    dirs::create_module(lua)?)?;
    platform.set("system",  system::create_module(lua)?)?;
    platform.set("desktop", desktop::create_module(lua)?)?;
    platform.set("env",     env::create_module(lua)?)?;
    lua.globals().set("ext", {
        let ext: Table = lua.globals().get("ext")?;
        ext.set("platform", platform)?;
        ext
    })?;
    Ok(())
}
```

### 3.4 现存 sys.rs 的废弃

- 删除 `rust/src/sys.rs`
- 从 `lib.rs` 中移除 `pub mod sys` 和 `ext.set("sys", ...)` 注册块
- `register_modules()` 中改为调用 `platform::register(&lua)`

---

## 4. Lua 侧设计

### 4.1 删除

| 文件 | 原因 |
|------|------|
| `src/xiyan/platform/XiYuanPlatform.lua` (1219 行) | 全部实现移至 Rust |
| `src/xiyan/platform/XiYuanPlatformWindows.lua` (620 行) | 平台特定功能或废弃或移入 Rust |
| `src/xiyan/platform/XiYuanPlatformLinux.lua` (~100 行) | 同上 |
| `src/xiyan/platform/XiYuanPlatformMacOS.lua` (~600 行) | 同上 |
| `src/xiyan/platform/XiYuanPlatformAndroid.lua` (~50 行) | 同上 |

### 4.2 保留并修改

#### `XiYuanEnv.lua`

保留全部逻辑。此模块是**诊断工具**，不做系统调用，只输出针对平台的修复建议。将 `detect_platform_raw()` 改为委托 Rust：

```lua
-- 修改前
local function detect_platform_raw()
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return "windows"
    ...
end

-- 修改后
local function detect_platform_raw()
    return ext.platform.system.os_name()
end
```

#### `platform/index.lua`

重写为薄封装，仅保留便捷查询方法：

```lua
-- platform/index.lua — 薄封装层，实现全部委托 Rust ext.platform
local Platform = {}

Platform.PLATFORM = {
    LINUX = "linux", WINDOWS = "windows", MACOS = "macos", ANDROID = "android",
    UNKNOWN = "unknown",
}

Platform.ARCH = {
    X86_64 = "x86_64", X86 = "x86",
    ARM64 = "arm64", ARM32 = "arm32",
    RISCV64 = "riscv64", RISCV32 = "riscv32",
    UNKNOWN = "unknown",
}

function Platform.detect()
    local ok, name = pcall(function() return ext.platform.system.os_name() end)
    if ok then return name end
    return "linux" -- 最终回退（Rust 后端不可用时）
end

Platform.is_linux   = function() return Platform.detect() == "linux" end
Platform.is_windows = function() return Platform.detect() == "windows" end
Platform.is_macos   = function() return Platform.detect() == "macos" end
Platform.is_android = function() return Platform.detect() == "android" end

return Platform
```

**注意**：不再暴露 `XiYuanPlatform.new()` OOP 模式。业务代码中无人实例化平台对象。

### 4.3 适配

| 文件 | 行号 | 改动 |
|------|------|------|
| `xiyan/ui/notify/XiYuanNotifyDesktop.lua` | 99 | `Platform._detect_platform()` → `ext.platform.system.os_name()` |
| `xiyan.lua` | 109 | 无需改动（仅引用 `XiYuanEnv`，保留不动） |

---

## 5. 迁移步骤

### Step 1: Rust 模块组 + 注册（纯增量，不破坏现有功能）

- [ ] 新建 `rust/src/platform/mod.rs` + 6 个子模块
- [ ] 实现所有函数 + 单元测试
- [ ] `mod.rs` 中编写 `register()` 函数
- [ ] 在 `lib.rs` 中添加 `pub mod platform`，暂不调用（新旧并存，验证编译）

### Step 2: 切换调用方

- [ ] `lib.rs`: 移除 `pub mod sys`，`register_modules()` 中调用 `platform::register()`
- [ ] 删除 `rust/src/sys.rs`
- [ ] 删除 5 个 Lua 旧平台文件
- [ ] 重写 `platform/index.lua`
- [ ] 修 `XiYuanNotifyDesktop.lua:99`

### Step 3: 验证

- [ ] `cargo test --lib` — Rust 侧全部通过
- [ ] `cargo build` — 无编译警告
- [ ] `lua src/xiyan.lua` — 启动 + XiYuanEnv 诊断正常工作
- [ ] 如 Flutter 构建可用：`flutter build windows` / `linux`

### Step 4: 清理

- [ ] 更新 `ARCHITECTURE.md` — 平台层从 Lua 移至 Rust
- [ ] 更新 `CROSS_PLATFORM_PLAN.md` — 标记所有 shell-command 问题为已解决
- [ ] 更新 `lib.rs` 模块表注释（sys → platform）

---

## 6. 风险与缓解

| 风险 | 概率 | 缓解 |
|------|------|------|
| Rust `std::env::consts::OS` 返回值与 Lua 侧预期不一致 | 低 | 编译期常量保证正确；`"linux"`/`"macos"`/`"windows"` 与 Lua 侧定义完全对齐 |
| 系统目录路径与 Lua 版不同 | 低 | 统一使用相同的环境变量回退链 |
| `include_dir!` 编译期嵌入失败（文件被删除） | 中 | Step 2 先改 Rust 侧注册，再删 Lua 文件 |
| Windows 路径分隔符行为差异 | 低 | Rust `std::path` 自动处理，比 Lua 字符串拼接更可靠 |

---

## 7. 后续模块迁移优先级

### 高优先级（强烈建议下批迁移）

| 模块 | 文件 | 收益 |
|------|------|------|
| MIME 解析 | `protocol/XiYuanMIME.lua` (27KB) | CPU 密集型二进制解析，Rust 快 10-50x |
| 拼写检查 | `spell/XiYuanSpellChecker.lua` (28KB) | 编辑距离算法天然适合 Rust |
| E2EE 密钥管理 | `crypto/XiYuanKeyManager.lua` (35KB) | 敏感操作需要 Rust 内存安全保证 |
| 规则引擎 | `org/XiYuanRuleEngine.lua` (27KB) | 海量邮件匹配的热路径性能瓶颈 |

### 中优先级（有条件再做）

| 模块 | 条件 |
|------|------|
| 离线队列 `offline/XiYuanOffline.lua` | 若涉及并发同步/冲突解决 → Rust |
| 清理向导 `tools/XiYuanCleanupWizard.lua` | 大文件去重遍历 → Rust 更快 |
| E2EE 端到端加密 `crypto/XiYuanE2EE.lua` | 核心加密已在 Rust，当前够用 |

### 低优先级（建议留在 Lua）

`service/`、`ui/`、`i18n/`、`market/`、`qa/`、`cache/` — 业务编排、UI 逻辑、数据驱动、测试框架，Lua 灵活性是优势。

---

## 8. 拒绝的替代方案

### 方案 A: 扩展现有 sys.rs
扩展 `sys.rs` 到 ~500 行而非拆分子模块。拒绝原因：单一文件承担过多职责，违背模块化原则。

### 方案 B: 引入外部 crate
使用 `dirs`/`open`/`hostname` 等社区 crate。拒绝原因：增加依赖链，Rust stdlib 足以覆盖全部功能。

### 方案 C: 向后兼容 sys 模块
保留 `ext.sys.*` 旧 API 路径。拒绝原因：有意不保留向后兼容，鼓励一次性迁移。
