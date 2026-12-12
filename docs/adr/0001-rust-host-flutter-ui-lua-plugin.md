# ADR-0001: Rust 宿主 + Flutter 前端 + WASM 插件运行时

> **历史记录**（核对 2026-12-12）：本 ADR 记录当时的设计决策，文中结构与数字不代表现状。
> **现状入口**：[../ARCHITECTURE.md](../ARCHITECTURE.md)；安全相关决策见 [./0014-sentinel-security.md](./0014-sentinel-security.md)。

**日期:** 2026-05-14  
**修订:** 2026-05-28  
**状态:** 已修订 (V3.5.2)

## 背景

XiYuan Mailbox 需要一个跨平台桌面邮件客户端，同时支持用户自定义扩展。核心需求：

1. 跨平台（Windows / macOS / Linux，ARM64 / RISC-V）
2. 安全的第三方插件系统（用户可安装社区插件）
3. 离线 AI 能力（本地 LLM）
4. 单文件分发（无运行时依赖）

## 决策

采用**两层架构**：Rust 为核心宿主，Flutter 为 UI 层，WASM（wasmtime）为插件运行时。

```
┌─────────────────────────────────┐
│  Flutter (Dart) — UI            │  ← 响应式 UI，跨平台
│  flutter_rust_bridge            │  ← 类型安全 FFI
├─────────────────────────────────┤
│  Rust (xiyuan-core) — 宿主      │  ← 所有业务逻辑 + 系统调用
│  WASM (wasmtime) — 插件运行时   │  ← 沙箱化用户插件
└─────────────────────────────────┘
```

> 注：V3.5.2 之前采用 Lua 5.5 (mlua) 作为插件运行时，后迁移至 WASM。详见下方 [V3.5.2 修订](#v352-修订) 章节。

## 拒绝的替代方案

### Electron + TypeScript

- ❌ 内存占用高（~200MB baseline vs ~50MB）
- ❌ 无法编译到 RISC-V
- ❌ Node.js 沙箱不如 WASM 隔离彻底
- ❌ 无法内嵌 AI 推理运行时

### 纯 Rust (egui / iced)

- ❌ UI 框架生态不成熟，缺乏复杂数据表格和富文本控件
- ❌ 响应式布局实现成本高
- ❌ 移动端无路径

### 纯 Flutter/Dart

- ❌ Dart 缺乏系统级 API（文件监控、进程管理）
- ❌ 无法编译到 RISC-V（Flutter 引擎限制）

### Python (PySide / Qt)

- ❌ 无法单文件分发（需 Python 运行时）
- ❌ 启动慢
- ❌ GIL 限制并发

### Lua 5.5 (mlua) — 已被替代

- ❌ Lua 增加了三语言栈（Rust + Dart + Lua）的复杂度，构建与调试成本高
- ❌ mlua 绑定代码冗长（约 10000 行），维护负担大
- ❌ Lua 沙箱基于 _ENV 机制，隔离不如 WASM 线性内存沙箱彻底
- ❌ WASM 生态更活跃，插件可使用 Rust / C / Go / AssemblyScript 等多种语言编写

## 后果

### 优势

- 两层架构简化了构建工具链（cargo + flutter），去除了 Lua 编译环节
- flutter_rust_bridge 提供编译期类型安全，消除手写 FFI 错误
- WASM 沙箱提供进程级隔离，安全性优于 Lua _ENV
- Rust 编译到 LLVM IR，覆盖所有目标平台
- WASM 插件可跨语言编写（Rust / C / Go / AssemblyScript），生态更活跃
- wasmtime 支持 WASI，插件可安全访问有限系统资源

### 代价

- 两个语言栈仍需两个构建工具链（cargo + flutter）
- 团队需要掌握 Rust + Dart 两种语言（原需三种）
- WASM 模块体积通常大于 Lua 脚本
- 跨语言调试仍比单语言复杂

## V3.5.2 修订

### 迁移背景

V3.5.2 之前，插件系统基于 Lua 5.5 (mlua) 实现。随着项目演进，Lua 插件运行时暴露以下问题：

1. **三语言栈复杂度** — Rust + Dart + Lua 三套构建工具链增加 CI/CD 维护成本
2. **绑定代码冗长** — mlua 绑定层约 10000 行 Rust 代码，每新增一个 API 需手写绑定
3. **沙箱隔离不足** — Lua _ENV 机制依赖代码规范，无法防止恶意插件通过 FFI 绕过沙箱
4. **生态局限** — Lua 生态第三方库有限，插件开发者选择面窄

### 迁移方案

- 插件运行时从 Lua 5.5 (mlua) 替换为 WASM (wasmtime)
- 已有 Lua 插件提供迁移指南，转换为 Rust/C 编译的 WASM 模块
- WASM 插件通过 `wasmtime::Linker` 注入宿主 API，实现与原 Lua 插件等价的功能
- Rust `wasm/` 模块负责运行时管理、API 注入与沙箱配置

### 影响范围

| 变更项 | 变更前 | 变更后 |
|--------|--------|--------|
| 插件运行时 | Lua 5.5 (mlua) | WASM (wasmtime) |
| 沙箱机制 | Lua _ENV | WASM 线性内存 + 能力模型 |
| 插件语言 | Lua | Rust / C / Go / AssemblyScript |
| 架构层数 | 三层（Rust + Dart + Lua） | 两层（Rust + Dart）+ WASM 运行时 |
| 构建工具链 | cargo + flutter + Lua | cargo + flutter |
| 绑定代码量 | ~10000 行 mlua 绑定 | ~3000 行 wasmtime API 注入 |
