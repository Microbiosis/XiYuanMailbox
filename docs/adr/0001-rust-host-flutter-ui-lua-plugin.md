# ADR-0001: Rust 宿主 + Flutter 前端 + Lua 插件运行时

**日期:** 2026-05-14  
**状态:** 已采纳

## 背景

XiYuan Mailbox 需要一个跨平台桌面邮件客户端，同时支持用户自定义扩展。核心需求：

1. 跨平台（Windows / macOS / Linux，ARM64 / RISC-V）
2. 安全的第三方插件系统（用户可安装社区插件）
3. 离线 AI 能力（本地 LLM）
4. 单文件分发（无运行时依赖）

## 决策

采用**三层架构**：Rust 为核心宿主，Flutter 为 UI 层，Lua 为插件运行时。

```
┌─────────────────────────────────┐
│  Flutter (Dart) — UI            │  ← 响应式 UI，跨平台
│  flutter_rust_bridge            │  ← 类型安全 FFI
├─────────────────────────────────┤
│  Rust (xiyuan-core) — 宿主      │  ← 所有业务逻辑 + 系统调用
│  Lua 5.5 (mlua) — 插件运行时    │  ← 沙箱化用户脚本
└─────────────────────────────────┘
```

## 拒绝的替代方案

### Electron + TypeScript

- ❌ 内存占用高（~200MB baseline vs ~50MB）
- ❌ 无法编译到 RISC-V
- ❌ Node.js 沙箱不如 Lua _ENV 隔离彻底
- ❌ 无法内嵌 AI 推理运行时

### 纯 Rust (egui / iced)

- ❌ UI 框架生态不成熟，缺乏复杂数据表格和富文本控件
- ❌ 响应式布局实现成本高
- ❌ 移动端无路径

### 纯 Flutter/Dart

- ❌ Dart 缺乏系统级 API（文件监控、进程管理）
- ❌ 无法嵌入 Lua 运行时
- ❌ 无法编译到 RISC-V（Flutter 引擎限制）

### Python (PySide / Qt)

- ❌ 无法单文件分发（需 Python 运行时）
- ❌ 启动慢
- ❌ GIL 限制并发

## 后果

### 优势
- 每个语言承担最擅长的角色：Rust 管系统和安全，Flutter 管 UI，Lua 管可扩展性
- flutter_rust_bridge 提供编译期类型安全，消除手写 FFI 错误
- Lua 5.5 的 _ENV 机制天然适合沙箱化
- Rust 编译到 LLVM IR，覆盖所有目标平台

### 代价
- 三个语言栈 = 三个构建工具链（cargo + flutter + Lua）
- 团队需要掌握 Rust + Dart + Lua 三种语言
- 跨语言调试比单语言复杂
- Lua 生态的第三方库远少于 JavaScript
