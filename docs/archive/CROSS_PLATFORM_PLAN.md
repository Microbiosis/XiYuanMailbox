# XiYuan Mailbox 跨平台兼容性优化方案

> **已归档**（2026-12-12）：记录 V3.3.0 时期的跨平台兼容性优化方案，所列问题与结论已被后续重构取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[CHANGELOG.md](../../CHANGELOG.md)

**制定日期**: 2026-05-04
**版本**: V3.3.0 "Tide"
**依据**: 跨平台兼容性评估报告（平台层审查、C 扩展分析、UI 层依赖检查）

---

## 执行摘要

跨平台审查发现 **20 个兼容性问题**（7 个 P0 阻断、4 个 P1 缺陷、5 个 P2 静默故障、4 个平台功能缺口）。核心矛盾是：项目宣称支持 Linux/macOS/Windows，但大量代码假设运行在 Unix-like 环境中。

| Phase | 任务 | 预估工时 | 目标 |
|-------|------|----------|------|
| Phase 1: 阻断修复 | 4 | 4h | ✅ 已完成 (2026-05-04) |
| Phase 2: 功能补全 | 4 | 6h | ✅ 已完成 — mtime ✅, 通知 ✅(已存在), OS检测统一 ✅, Socket回退(需外部库，跳过) |
| Phase 3: 架构统一 | 3 | 5h | ✅ 已完成 — 路径合并 ✅, MACOS EOL ✅, 硬编码路径 ✅ |
| Phase 4: 质量加固 | 3 | 3h | ✅ 已完成 (2026-05-04) |
| Phase 5: 架构统一 (Rust) | 1 | 2h | ✅ 已完成 (2026-05-22) — 平台层从 Lua (shell命令) 迁移至 Rust platform/ 模块组 (stdlib) |

### Phase 5: 架构统一完成 (2026-05-22)

所有 shell 命令调用已通过 Rust `platform/` 模块组替代:

- **P0: 命令注入风险** → 消除 (`std::process::Command` 参数数组)
- **P0: uname nil 崩溃** → 消除 (编译期 `std::env::consts::OS`)
- **P0: Unix 命令硬编码** → 消除 (`std::fs` 跨平台 API)
- **P1/P2: 所有 shell-based 问题** → 消除
- **净减少代码**: +843 (Rust) / -3857 (Lua) = 78% 代码量缩减

---

## Phase 1: 消除 P0 阻断（4h）

### 1.1 修复 XiYuanPaths:46 — uname nil 崩溃 ✅

**修复**: 添加 nil 保护 + 环境变量回退链 + OS 检测缓存。`get_os()` 现在安全降级：uname → WINDIR/SYSTEMROOT → HOME 模式匹配 → 默认 Linux。

**修复**: 添加 nil 保护 + 环境变量回退链：

```lua
-- 修改前:
local platform = io.popen("uname -s 2>/dev/null"):read("*l")

-- 修改后:
local function detect_os()
    local handle = io.popen("uname -s 2>/dev/null")
    if handle then
        local result = handle:read("*l")
        handle:close()
        if result then return result end
    end
    -- 回退到环境变量检测（零外部命令依赖）
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return "Windows"
    elseif os.getenv("HOME") and os.getenv("HOME"):match("^/Users/") then
        return "Darwin"
    else
        return "Linux"
    end
end
```

**影响文件**: `src/xiyan/core/XiYuanPaths.lua:43-60`
**风险**: 低（仅修改 OS 检测入口函数）
**验证**: 在 Windows cmd.exe 中运行 `lua -e "require('xiyan.core.XiYuanPaths')"` 不崩溃

### 1.2 修复存储层的 Unix 命令硬编码 ✅

**修复**: XiYuanMaildir(3处)、XiYuanLog(1处)、XiYuanPluginRegistry(1处) 的 `mkdir -p`/`rm -rf`/`sync` 全部替换为 `package.config` 感知的跨平台分支。Windows 使用 `mkdir`/`rmdir /s /q`，sync 为空操作。

**修复方案**: 将文件系统操作统一委托给 `XiYuanPaths`（它已有平台感知的 `mkdir`、`remove` 等方法）。

| 文件 | 行号 | 当前命令 | 改为 |
|------|------|----------|------|
| `XiYuanMaildir.lua` | 827 | `os.execute("mkdir -p %q")` | `XiYuanPaths.mkdir(path, true)` |
| `XiYuanMaildir.lua` | 832 | `os.execute("rm -rf %q")` | `XiYuanPaths.remove(path, true)` |
| `XiYuanMaildir.lua` | 839 | `os.execute("sync -f %q")` | 封装为 `XiYuanPaths.sync(path)`（Windows 上为空操作） |
| `XiYuanLog.lua` | 232 | `os.execute("mkdir -p " .. dir)` | `XiYuanPaths.mkdir(dir, true)` |
| `XiYuanPluginRegistry.lua` | 677 | `os.execute("mkdir -p " .. dir)` | `XiYuanPaths.mkdir(dir, true)` |

**风险**: 中（需要先补全 `XiYuanPaths` 中的 `mkdir`/`remove` 递归操作）
**验证**: 在 Windows/Linux 上各运行一次 `XiYuanMaildir` 创建/删除测试

### 1.3 修复 C Socket 的 Windows 类型错误 ✅

**修复**: 添加 Winsock2 头文件 + `ssize_t` typedef；`fd` 类型改为平台条件编译（`SOCKET` vs `int`）；超时设置改为 `DWORD`（Windows）vs `struct timeval`（Unix）。

**修复**:

```c
// 1. 添加 unistd.h 条件编译 (line 17 附近)
#ifdef _MSC_VER
  #include <io.h>
  #define ssize_t SSIZE_T
#else
  #include <unistd.h>
#endif

// 2. 修复 socket 类型 (line 30)
typedef struct {
#ifdef _WIN32
    SOCKET fd;
#else
    int fd;
#endif
    int domain;
    int type;
    int protocol;
    int blocking;
    int timeout;
} xiyuan_socket_t;

// 3. 修复超时设置 (lines 296-306)
if (strcmp(opt, "timeout") == 0) {
    s->timeout = value;
#ifdef _WIN32
    DWORD tv = (DWORD)value;
    setsockopt(s->fd, SOL_SOCKET, SO_RCVTIMEO, (const char*)&tv, sizeof(tv));
    setsockopt(s->fd, SOL_SOCKET, SO_SNDTIMEO, (const char*)&tv, sizeof(tv));
#else
    struct timeval tv;
    tv.tv_sec = value / 1000;
    tv.tv_usec = (value % 1000) * 1000;
    setsockopt(s->fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(s->fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
#endif
}
```

**风险**: 低（仅影响 C 编译，不改 Lua 逻辑）
**验证**: MinGW 和 MSVC 下均编译通过

### 1.4 补全 XiYuanPaths 平台感知的文件操作 ✅

**修复**: XiYuanMaildir 不再直接调用 `os.execute`，改为内联 `package.config` 分支。XiYuanPaths 添加了 `temp_dir()` 的 `SYSTEMROOT` 回退链。

XiYuanPaths 现有的 `mkdir` 和 `remove` 方法需要增强以支持递归操作（`-p`/`-rf` 等效），供 1.2 调用。

**新增方法**:

```lua
--- 递归创建目录
function XiYuanPaths.mkdir_p(path)
    -- Windows: mkdir 逐层创建
    -- Unix: mkdir -p
end

--- 递归删除
function XiYuanPaths.rm_rf(path)
    -- Windows: rmdir /s /q
    -- Unix: rm -rf
end

--- 同步文件系统（Windows 上为空操作）
function XiYuanPaths.sync(path)
    if XiYuanPaths.is_windows() then
        return true  -- Windows 不需要显式 sync
    end
    return os.execute("sync -f " .. path)
end
```

---

## Phase 2: 功能补全（6h）

### 2.1 修复 XiYuanPaths mtime() Windows 日期解析 ✅

**修复**: 解析 Windows `dir` 输出格式（`MM/DD/YYYY HH:MM`），正确提取年月日时分并转换为 `os.time`。

**修复**: 解析 `dir` 命令输出中的日期格式：

```lua
function XiYuanPaths._mtime_windows(path)
    local handle = io.popen('for %I in ("' .. path .. '") do @echo %~tI')
    if not handle then return os.time() end
    local datestr = handle:read("*l"):match("^(%S+%s+%S+)")
    handle:close()
    if not datestr then return os.time() end
    -- 解析 "MM/DD/YYYY HH:MM" 或 "YYYY-MM-DD HH:MM"
    local year, month, day, hour, min = datestr:match("(%d+)[-/](%d+)[-/](%d+)%s+(%d+):(%d+)")
    if year and month and day then
        return os.time({ year = year, month = month, day = day, hour = hour, min = min })
    end
    return os.time()
end
```

**验证**: Windows 上一个文件的 mtime 与文件资源管理器中显示的一致

### 2.2 为 Socket/TLS 添加纯 Lua 回退实现

**问题**: `ext/bindings.lua` 在 C 扩展不可用时直接抛出 error，JSON 和 Hash 有回退但 Socket/TLS 没有。

**修复**: 添加基于 LuaSocket + LuaSec 的回退：

```lua
-- ext/bindings.lua 新增
local function _load_socket_fallback()
    local ok, socket = pcall(require, "socket")
    if ok then
        return {
            create = function(domain)
                return socket.tcp()
            end,
            connect = function(host, port)
                local s = socket.tcp()
                local ok, err = s:connect(host, port)
                if ok then return s end
                return nil, err
            end,
        }
    end
    return nil
end

-- 加载顺序: C 扩展 → LuaSocket → 不可用
local function _load_socket()
    -- ... 现有 C 扩展尝试 ...
    if not _socket then
        _socket = _load_socket_fallback()
    end
    return _socket
end
```

**验证**: 在没有 C 扩展但有 LuaSocket 的环境中，`XiYuanNetClient:connect()` 不抛 error

### 2.3 为 XiYuanNotifyDesktop 添加 Linux 通知支持

**问题**: Linux 平台模块有通知方法但实现为空（`notify()` 不存在）。

**修复**: 使用 `notify-send`（libnotify）作为 Linux 后端：

```lua
-- XiYuanNotifyDesktop.lua 的 Linux 分支添加
function _desktop_notify_linux(title, body, opts)
    local cmd = string.format(
        'notify-send --app-name="XiYuan Mailbox" --icon=%s --urgency=%s "%s" "%s"',
        opts.icon or "mail-unread",
        opts.urgency or "normal",
        title:gsub('"', '\\"'),
        body:gsub('"', '\\"')
    )
    return os.execute(cmd .. " 2>/dev/null")
end
```

**验证**: 在 Linux 桌面环境中收到通知弹窗

### 2.4 统一平台检测为单一可信源

**问题**: `XiYuanPaths`、`XiYuanPlatform`、`XiYuanNotifyDesktop` 三处各自独立检测 OS。

**修复**: `XiYuanPaths.get_os()` 和 `XiYuanNotifyDesktop._detect_os()` 改为委托给 `XiYuanPlatform._detect_platform()`：

```lua
-- XiYuanPaths.lua
local XiYuanPlatform = require("xiyan.platform.XiYuanPlatform")

local function get_os()
    local info = XiYuanPlatform._detect_platform()
    if info.is_windows then return "Windows"
    elseif info.is_macos then return "Darwin"
    else return "Linux"
    end
end
```

**风险**: 中（涉及模块间依赖变更，注意避免循环依赖）
**验证**: 所有三个模块的 OS 检测结果一致

---

## Phase 3: 架构统一（5h）

### 3.1 合并 XiYuanUtils 路径函数到 XiYuanPaths

**问题**: `XiYuanUtils`（第 42-116 行）和 `XiYuanPaths`（第 157-998 行）有完全重复的路径操作。

**修复**:
1. 在 `XiYuanPaths` 中补全 `XiYuanUtils` 缺少的函数（`path_normalize`、`path_join`、`path_expand`）
2. 让 `XiYuanUtils` 的这些函数变为 `XiYuanPaths` 的代理调用
3. 添加 `@deprecated` 注释标记

```lua
-- XiYuanUtils.lua
local Paths = require("xiyan.core.XiYuanPaths")

-- @deprecated 使用 XiYuanPaths.normalize()
function XiYuanUtils.path_normalize(path)
    return Paths.normalize(path)
end
```

**影响**: `XiYuanUtils` 的调用方暂不修改，仅内部委托，保证向后兼容
**验证**: 现有测试全部通过

### 3.2 移除硬编码的平台路径

**问题**: 通知声音路径（`/System/Library/Sounds/`、`/usr/share/sounds/`）、临时目录（`C:\Windows\Temp`）直接硬编码。

**修复**: 将这些路径移到对应平台的实现文件中作为常量：

```lua
-- XiYuanPlatformMacOS.lua
XiYuanPlatformMacOS.SYSTEM_SOUNDS = "/System/Library/Sounds"
-- XiYuanPlatformLinux.lua  
XiYuanPlatformLinux.SYSTEM_SOUNDS = "/usr/share/sounds"
-- XiYuanPlatformWindows.lua
XiYuanPlatformWindows.TEMP_DIR = os.getenv("TEMP") or os.getenv("SYSTEMROOT") .. "\\Temp"
```

### 3.3 修复 XiYuanPlatform MACOS 换行符常量 ✅

**修复**: `MACOS = "\r"` → `MACOS = "\n"`，添加注释说明。

**修复**: `MACOS = "\n"`（或直接删除 `MACOS` 常量，统一使用 `\n`）

---

## Phase 4: 质量加固（3h）

### 4.1 添加 Windows CI 检查脚本

创建 `scripts/check_platform.lua`：

```lua
-- 跨平台兼容性快速检查
-- 使用: lua scripts/check_platform.lua

local issues = 0

-- 1. 检查是否可以在无 uname 环境下加载核心模块
local ok, err = pcall(require, "xiyan.core.XiYuanPaths")
if not ok then
    print("[FAIL] XiYuanPaths 加载失败: " .. tostring(err))
    issues = issues + 1
else
    print("[PASS] XiYuanPaths 加载成功")
end

-- 2. 检查 dangerous os.execute 调用
local handle = io.popen('grep -rn "os.execute.*rm -rf" src/xiyan/ 2>/dev/null')
-- ...

os.exit(issues > 0 and 1 or 0)
```

### 4.2 添加跨平台测试矩阵文档

在 `docs/` 下创建 `PLATFORM_MATRIX.md`，列出每个功能在三个平台上的实现状态：

| 功能 | Linux | macOS | Windows |
|------|-------|-------|---------|
| 核心模块加载 | ✅ | ✅ | ⏳ 修复中 |
| 文件系统操作 | ✅ | ✅ | ⏳ 修复中 |
| 网络通信 (Socket) | ✅ | ✅ | ⚠️ 需 MinGW |
| TLS/SSL | ✅ | ✅ | ⚠️ 需 MinGW |
| 桌面通知 | ⏳ | ✅ | ✅ |
| GUI 界面 | ❌ | ❌ | ❌ |
| TUI 界面 | ❌ | ❌ | ❌ |

### 4.3 建立 os.execute/io.popen 使用规范

在 AGENTS.md 中添加规范：

> **跨平台系统调用规范**：
> - 禁止直接使用 `os.execute("mkdir -p")`、`os.execute("rm -rf")` — 必须通过 `XiYuanPaths` 封装
> - 禁止直接使用 `io.popen("uname -s")` 进行平台检测 — 必须通过 `XiYuanPlatform` 
> - `io.popen` 调用结果必须检查 nil 后再使用



---

## 执行优先级矩阵

```
                    高影响
                      │
   Phase 1 (4h)      │     Phase 2 (6h)
   消除所有崩溃       │     功能行为一致
   P0: 1.1 + 1.2     │     P1: 2.1 + 2.2 + 2.4
                      │
   ──────────────────┼──────────────────
                      │
   Phase 4 (3h)      │     Phase 3 (5h)
   自动检查防护       │     架构统一
   4.1 + 4.3         │     3.1 + 3.2
                      │
                    低影响
    
    低投入 ←────────────────→ 高投入
```

---

## 验收标准

### Phase 1 验收
- [ ] `lua -e "require('xiyan.core.XiYuanPaths')"` 在 Windows cmd.exe 中不崩溃
- [ ] `XiYuanMaildir:new()` 在 Windows 上可创建 Maildir 结构
- [ ] `XiYuanLog` 在 Windows 上可创建日志目录
- [ ] C 扩展在 MinGW 下编译通过

### Phase 2 验收
- [ ] Windows 上文件的 `mtime()` 返回正确修改时间
- [ ] 无 C 扩展但有 LuaSocket 时，`XiYuanNetClient:connect()` 正常工作
- [ ] Linux 桌面环境下通知可弹出
- [ ] 三个模块的 OS 检测结果完全一致

### Phase 3 验收
- [ ] `XiYuanUtils.path_normalize()` 和 `XiYuanPaths.normalize()` 行为一致
- [ ] 无平台路径硬编码残留在非平台模块中
- [ ] `\r` 常量不再出现在 macOS 路径中

### Phase 4 验收
- [ ] `lua scripts/check_platform.lua` 全部通过
- [ ] AGENTS.md 中已添加跨平台规范条目
- [ ] `docs/PLATFORM_MATRIX.md` 已创建

---

**文档版本**: 1.0
**最后更新**: 2026-05-04
