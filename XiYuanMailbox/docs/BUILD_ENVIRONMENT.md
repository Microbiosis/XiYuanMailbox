# XiYuanMailbox 编译环境记录

**快照时间**: 2026-05-02 01:54:46 CST (+0800)
**文件创建时间**: 2026-05-02 01:54:46 CST

---

## 记录信息

| 属性 | 值 |
|------|-----|
| 快照时间 | 2026-05-02 01:54:46 CST |
| 时区 | Asia/Shanghai (+0800) |
| 项目版本 | v3.2.0 "Stellar" |
| 快照生成 | 自动生成 |

---

## 编译工具链

### Lua 编译器

| 属性 | 值 |
|------|-----|
| Lua 版本 | Lua 5.5.0 |
| 版权 | Copyright (C) 1994-2025 Lua.org, PUC-Rio |
| 可执行文件 | /usr/local/bin/lua |
| 字节码编译器 | /usr/local/bin/luac |
| 编译器路径 | /usr/local/bin/lua |

### 编译工具

| 工具 | 状态 | 说明 |
|------|------|------|
| lua | ✅ 已安装 | Lua 5.5.0 解释器 |
| luac | ✅ 已安装 | Lua 字节码编译器 |
| luarocks | ❌ 未安装 | Lua 包管理器 |
| luacheck | ❌ 未安装 | Lua 静态分析工具 |

---

## 构建系统

### Makefile

| 属性 | 值 |
|------|-----|
| 构建工具 | GNU Make |
| 编译目标 | lua |
| 入口文件 | Makefile |
| 位置 | /workspace/projects/XiYuanMailbox/Makefile |

#### Makefile 目标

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

### LuaRocks 配置

| 属性 | 值 |
|------|-----|
| rockspec 文件 | xiyuan-mailbox-3.2.0-1.rockspec |
| 格式版本 | 3 |
| 包名 | xiyuan-mailbox |
| 版本 | 3.2.0-1 |
| 构建类型 | make |

#### rockspec 配置

```lua
rockspec_format = 3
version = "3.2.0-1"
package = "xiyuan-mailbox"

source = {
    url = "git+https://github.com/xiyuan-mailbox/xiyuan-mailbox.git",
    tag = "v3.2.0",
}

dependencies = {
    "lua >= 5.4, < 5.6",
}

build = {
    type = "make",
}

test = {
    type = "make",
    test_target = "test",
}
```

---

## 依赖配置

### 运行时依赖

| 依赖 | 版本要求 | 状态 |
|------|----------|------|
| Lua | >= 5.4, < 5.6 | ✅ Lua 5.5.0 |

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
| Lua 源码文件 | 119 |
| 测试文件 | 28 |
| 文档目录 | 2 |

### 编译路径设置

```lua
-- src/xiyan/init.lua
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path
_G.XIYUAN_LUA_PATH = "./src/?.lua;./src/?/init.lua;"
```

---

## 编译检查结果

### 字节码编译

| 模块 | 状态 |
|------|------|
| src/xiyan/version.lua | ✅ OK |
| src/xiyan/ui/XiYuanNotify.lua | ✅ OK |
| src/xiyan/ui/XiYuanNotifyCore.lua | ✅ OK |
| src/xiyan/ui/XiYuanNotifyDesktop.lua | ✅ OK |
| src/xiyan/ui/XiYuanNotifyTypes.lua | ✅ OK |

### 全部 UI 模块编译检查

```
XiYuanCLI.lua: OK
XiYuanEditor.lua: OK
XiYuanGUI.lua: OK
XiYuanGUIApp.lua: OK
XiYuanNotify.lua: OK
XiYuanNotifyCore.lua: OK
XiYuanNotifyDesktop.lua: OK
XiYuanNotifyTypes.lua: OK
XiYuanTUI.lua: OK
XiYuanTUIApp.lua: OK
XiYuanTheme.lua: OK
index.lua: OK
```

---

## 测试环境

### 测试框架

| 属性 | 值 |
|------|-----|
| 框架名称 | XiYuanTest |
| 入口文件 | tests/run.lua |
| 测试目录 | tests/unit/ |
| 测试文件数量 | 28 |

### 测试运行器配置

```lua
-- tests/run.lua
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path
_G.XIYUAN_LUA_PATH = "./src/?.lua;./src/?/init.lua;"
```

### 最新测试结果

| 测试文件 | 测试数 | 通过 | 失败 | 跳过 |
|----------|--------|------|------|------|
| test_xiyuan_notify.lua | 32 | 32 | 0 | 0 |

**测试状态**: ✅ 全部通过 (32/32)

---

## 版本信息

### 版本元数据

| 属性 | 值 |
|------|-----|
| 主版本 | 3 |
| 次版本 | 1 |
| 补丁版本 | 0 |
| 版本字符串 | 3.1.0 |
| 代号 | Ocean |
| 构建日期 | 20260501 |

### 运行时版本

| 属性 | 值 |
|------|-----|
| Lua 版本 | 5.5 |
| LuaJIT 版本 | 2.1 |
| OpenSSL 版本 | 1.1.0 |

### BUILD_INFO

| 属性 | 值 |
|------|-----|
| codename | Stellar |
| major | 3 |
| minor | 1 |
| patch | 0 |
| string | 3.1.0 |

---

## 构建配置目录

### 配置目录

| 目录 | 内容 |
|------|------|
| config/ | 应用配置 |
| config/themes/ | 主题配置 |
| config/default.toml | 默认配置 |

### 目录结构

```
XiYuanMailbox/
├── Makefile              - 构建入口
├── xiyuan-mailbox-3.2.0-1.rockspec  - 包描述
├── src/                  - 源码目录
├── tests/                - 测试目录
├── config/               - 配置目录
│   ├── default.toml
│   └── themes/
├── docs/                 - 文档目录
├── themes/               - 主题目录
├── plugins/              - 插件目录
└── data/                 - 数据目录
```

---

## 编译工作流

### 标准编译流程

```
1. 源码检查 (luac -p)
   └─ 语法检查所有 .lua 文件

2. 单元测试 (make test)
   └─ 运行 tests/unit/*/test_*.lua

3. 集成测试 (make test-integration)
   └─ 运行 tests/integration/*/test_*.lua

4. 代码检查 (make lint)
   └─ luacheck src/ tests/

5. 清理 (make clean)
   └─ 删除 .luac, *.log, coverage/

6. 发布 (make release)
   └─ 创建 release/*.tar.gz
```

### 开发编译流程

```
1. 修改源码
2. 运行测试 (make test)
3. 代码检查 (make lint)
4. 编译检查 (luac -p)
5. 提交代码
```

---

## 编译环境变量

| 变量 | 值 | 说明 |
|------|-----|------|
| LUA | lua | Lua 解释器 |
| LUA_INCDIR | (系统) | Lua 头文件目录 |
| LUA_LIBDIR | (系统) | Lua 库目录 |
| PREFIX | (系统) | 安装前缀 |

---

## 编译产物

### 字节码文件

| 路径 | 说明 |
|------|------|
| *.luac | 编译后的字节码文件 |

### 构建产物

| 路径 | 说明 |
|------|------|
| *.log | 运行日志 |
| coverage/ | 覆盖率报告 |
| test-results/ | 测试结果 |
| release/ | 发布包 |

---

## 快照记录

| 记录时间 | 说明 |
|----------|------|
| 2026-05-02 01:54:46 | 编译环境快照 |

---

*此文件记录编译环境快照，由系统自动生成*
