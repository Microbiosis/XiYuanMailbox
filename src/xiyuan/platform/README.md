# 汐源平台抽象层

跨平台兼容层，支持 Linux/macOS/Windows。

## 目录结构

```
src/xiyuan/platform/
├── init.lua              # 总入口，自动初始化
├── fs.lua                # 文件系统 (lfs 封装)
├── path.lua              # 路径工具
├── shell.lua             # Shell 命令封装
├── async.lua             # 异步执行 (协程 + lanes)
├── time.lua              # 时间工具
├── process.lua           # 进程管理
└── runtime.lua           # 运行时检测
```

## 快速开始

```lua
local platform = require("xiyuan.platform")

-- 文件操作
platform.fs.write("data.txt", "Hello")
local content = platform.fs.read("data.txt")

-- 路径操作
local full_path = platform.join("dir", "subdir", "file.txt")
local base = platform.basename("/path/to/file.txt")

-- 时间工具
local ts = platform.now()
local formatted = platform.format_time(ts, "%Y-%m-%d")

-- 进程信息
local pid = platform.getpid()
```

## API 文档

### platform.fs - 文件系统

| 函数 | 说明 | 返回值 |
|------|------|--------|
| `fs.read(path)` | 读取文件 | `content, err` |
| `fs.write(path, content)` | 写入文件 | `ok, err` |
| `fs.exists(path)` | 检查存在 | `boolean` |
| `fs.mkdir(path)` | 创建目录 | `ok, err` |
| `fs.listdir(path)` | 遍历目录 | `iterator` |
| `fs.walkdir(path, fn)` | 递归遍历 | - |
| `fs.lock(path)` | 文件锁 | `lock, err` |
| `fs.unlock(lock)` | 释放锁 | - |
| `fs.copy(src, dst)` | 复制文件 | `ok, err` |
| `fs.move(src, dst)` | 移动文件 | `ok, err` |
| `fs.remove(path)` | 删除文件 | `ok, err` |
| `fs.isdir(path)` | 是否目录 | `boolean` |
| `fs.isfile(path)` | 是否文件 | `boolean` |
| `fs.size(path)` | 文件大小 | `number` |
| `fs.mtime(path)` | 修改时间 | `number` |

### platform.async - 异步执行

| 函数 | 说明 | 场景 |
|------|------|------|
| `async.io(fn, cb)` | IO密集 | 邮件同步、文件读写 |
| `async.cpu(fn, cb)` | CPU密集 | 搜索、解析、计算 |
| `async.run(type, fn, cb)` | 自动类型 | 自动选择 |
| `async.wait(task_id)` | 等待完成 | CPU任务结果 |
| `async.io_parallel(tasks, cb)` | 并行IO | 批量读取 |
| `async.cpu_parallel(tasks, cb)` | 并行CPU | 批量计算 |

### platform.runtime - 运行时

| 函数 | 说明 | 返回值 |
|------|------|--------|
| `runtime.os()` | 操作系统 | `"windows"` `"linux"` `"macos"` |
| `runtime.has_lfs()` | lfs可用 | `boolean` |
| `runtime.has_lanes()` | lanes可用 | `boolean` |
| `runtime.is_windows()` | 是否Windows | `boolean` |
| `runtime.is_unix()` | 是否Unix | `boolean` |
| `runtime.diagnose()` | 诊断报告 | - |

### platform.path - 路径工具

| 函数 | 说明 |
|------|------|
| `path.join(...)` | 路径拼接 |
| `path.dirname(path)` | 目录部分 |
| `path.basename(path)` | 文件名部分 |
| `path.extname(path)` | 扩展名 |
| `path.normalize(path)` | 标准化分隔符 |
| `path.expand_user(path)` | 展开 `~` |
| `path.abs(path)` | 绝对路径 |

## 架构图

```
┌────────────────────────────────────────────┐
│                  应用层                     │
└──────────────────┬─────────────────────────┘
                   │
┌──────────────────▼─────────────────────────┐
│             platform (init)                │
│  自动初始化 │ 便捷函数 │ 诊断报告          │
└──────────────────┬─────────────────────────┘
                   │
┌──────────────────▼─────────────────────────┐
│              platform.fs                    │
│  文件读写 │ 目录遍历 │ 文件锁              │
└──────────────────┬─────────────────────────┘
                   │
        ┌──────────┴──────────┐
        ▼                     ▼
┌───────────────┐     ┌───────────────┐
│   async.io    │     │   async.cpu   │
│   (协程)      │     │   (Lanes)     │
│               │     │               │
│ 邮件同步      │     │ 邮件搜索      │
│ 网络请求      │     │ 索引构建      │
│ UI响应        │     │ 批量解析      │
└───────────────┘     └───────────────┘
```

## 运行示例

```bash
cd ./汐源邮箱/src
lua xiyuan/platform/example.lua
```

预期输出:
```
=== 1. 环境诊断 ===
========================================
  汐源平台抽象层 v1.0.0 诊断报告
========================================

[运行环境]
  操作系统: linux

[依赖库]
  LuaFileSystem: ✓ 已安装
  LuaLanes:      ✗ 未安装

[可用功能]
  文件系统:      ✓
  异步执行:      ✓
  路径工具:      ✓

=== 2. 文件系统操作 ===
写入文件: 成功
...
```

## 无降级策略

```lua
-- 如果 lfs 不可用，直接报错
local fs = require("xiyuan.platform.fs")
-- Error: 请安装 LuaFileSystem: luarocks install luafilesystem

-- 如果 lanes 不可用，CPU任务报错
async.cpu(function() end)
-- Error: 请安装 LuaLanes: luarocks install lanes
```

## 版本历史

### v1.0.0 (当前)
- 重写文件系统层，移除冗余方法
- 统一协程/Lanes异步接口
- 强制依赖检查，无降级
- 路径处理工具内嵌

## 许可证

MIT License
