# XiYuanMailbox 编译环境记录

> **已归档**（2026-12-12）：记录 2026-05-02 的编译环境快照，所记 Lua 工具链与依赖已随 Rust 宿主迁移失效。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[DOC_INVENTORY.md](../DOC_INVENTORY.md)

**快照时间**: 2026-05-02 11:35:46 CST (+0800)
**文件创建时间**: 2026-05-02 11:35:46 CST

---

## 记录信息

| 属性 | 值 |
|------|-----|
| 快照时间 | 2026-05-02 11:35:13 CST |
| 时区 | Asia/Shanghai (+0800) |
| 项目版本 | V3.3.0 "Tide" |
| 快照生成 | 自动生成 |

---

## 编译工具链

### Lua 编译器

| 属性 | 值 |
|------|-----|
| Lua 版本 | Lua 5.5.0 |
| 版权 | Copyright (C) 1994-2025 Lua.org, PUC-Rio |
| 编译器路径 | /usr/local/bin |

### 编译工具

| 工具 | 状态 | 说明 |
|------|------|------|
| lua | ✅ 已安装 | Lua 5.5.0 解释器 |
| luac | ✅ 已安装 | Lua 字节码编译器 |
| luarocks | ❌ 未安装 | Lua 包管理器 |
| luacheck | ❌ 未安装 | Lua 静态分析工具 |

### 工具路径

| 工具 | 路径 |
|------|------|
| lua | /usr/local/bin/lua |
| luac | /usr/local/bin/luac |
| 编译产物 | /workspace/projects/lua-5.5.0/src/ |

---

## 构建系统

### Makefile

| 属性 | 值 |
|------|-----|
| 构建工具 | GNU Make |
| 编译目标 | lua |
| 入口文件 | Makefile |
| 位置 | /workspace/projects/XiYuanMailbox/Makefile |

### Makefile 目标

| 目标 | 说明 |
|------|------|
| help | 显示帮助信息 |
| test | 运行所有单元测试 |
| test-unit | 运行单元测试 |
| test-integration | 运行集成测试 |
| lint | 运行代码检查 |
| format | 格式化代码 |
| clean | 清理构建产物 |
| install | 安装依赖 |
| benchmark | 运行基准测试 |
| coverage | 生成覆盖率报告 |
| docs | 生成文档 |
| release | 创建发布包 |
| docker-build | 构建 Docker 镜像 |
| docker-test | Docker 测试 |
| quick | 快速测试 |
| watch | 监视模式 |

---

## 依赖配置

### 运行时依赖

| 依赖 | 版本要求 | 状态 |
|------|----------|------|
| Lua | >= 5.4, < 5.6 | ✅ 可用 |

### 可选依赖

| 依赖 | 用途 | 状态 |
|------|------|------|
| busted | 单元测试 | ❌ 未安装 |
| luacheck | 代码检查 | ❌ 未安装 |
| ldoc | 文档生成 | ❌ 未安装 |

---

## 项目编译配置

### 源码目录

| 属性 | 值 |
|------|-----|
| 源码根目录 | src/ |
| 模块根目录 | src/xiyan/ |
| 主入口 | src/xiyan/init.lua |
| 版本文件 | src/xiyan/version.lua |

### 源码统计

| 指标 | 数量 |
|------|------|
| Lua 源码文件 | 123 |
| 测试文件 | 30 |
| UI 模块数 | 21 |
| 代码总行数 | 69,292 |

---

## UI 模块编译检查

| 模块 | 行数 | 状态 |
|------|------|------|
| XiYuanCLI.lua | 70 | ✅ |
| XiYuanEditor.lua | 966 | ✅ |
| XiYuanGUI.lua | 776 | ✅ |
| XiYuanGUIApp.lua | 74 | ✅ |
| XiYuanNotify.lua | 59 | ✅ |
| XiYuanNotifyCore.lua | 1109 | ✅ |
| XiYuanNotifyDesktop.lua | 541 | ✅ |
| XiYuanNotifyTypes.lua | 278 | ✅ |
| XiYuanTUI.lua | 1046 | ✅ |
| XiYuanTUIApp.lua | 67 | ✅ |
| XiYuanTheme.lua | 750 | ✅ |
| index.lua | 122 | ✅ |

---

## Windows 开发环境

### 支持的 Windows 版本

| 版本 | 状态 |
|------|------|
| Windows 10 (1809+) | ✅ 支持 |
| Windows 11 | ✅ 支持 |
| Windows Server 2019+ | ✅ 支持 |

### Windows 特定功能

| 功能 | 模块 | 说明 |
|------|------|------|
| 平台检测 | XiYuanPlatformWindows | Windows 版本/SKU 检测 |
| 桌面通知 | XiYuanNotifyDesktop | Windows Toast 通知 |
| 注册表 | XiYuanPlatformWindows | 注册表读写 |
| PowerShell | XiYuanPlatformWindows | PowerShell 命令执行 |
| 快捷方式 | XiYuanPlatformWindows | 创建 Windows 快捷方式 |
| 路径处理 | XiYuanPaths | Windows 路径规范化 |

### Windows 安装指南

详见 [WINDOWS.md](../WINDOWS.md)

---

## 快照记录

| 记录时间 | 说明 |
|----------|------|
| 2026-05-02 11:35:46 | 编译环境快照 (复现) |

---

*此文件记录编译环境快照，由系统自动生成*
