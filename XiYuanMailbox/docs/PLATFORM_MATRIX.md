# XiYuan Mailbox 平台支持矩阵

**更新日期**: 2026-05-04
**版本**: v3.3.0 "Tide"

---

## 支持等级

| 等级 | 含义 |
|------|------|
| ✅ 完全支持 | 已实现，已测试 |
| ⚠️ 部分支持 | 已实现，存在已知限制 |
| 🔧 修复中 | 代码已修复，待验证 |
| ❌ 未实现 | 计划中但未开始 |
| — 不适用 | 该平台无此概念 |

---

## 平台 × 架构 兼容矩阵

| 平台 | x86_64 | x86 (i686) | ARM64 (AArch64) | ARM32 (ARMv7) | RISC-V 64 | RISC-V 32 |
|------|--------|------------|-----------------|---------------|-----------|-----------|
| **Linux** | ✅ | ✅ | ✅ | ✅ | ✅ | ⚠️ |
| **macOS** | ✅ (Intel) | — | ✅ (Apple M1-M4) | — | — | — |
| **Windows** | ✅ | ⚠️ | ✅ (ARM64) | — | — | — |
| **Android** | ⚠️ (模拟器) | — | ✅ (旗舰机型) | ✅ (主流机型) | ⚠️ (开发板) | — |

> macOS: x86_64 = Intel Mac, ARM64 = Apple Silicon (M1-M4, Rosetta 2 兼容)
> Windows: ARM64 = Surface Pro X / Snapdragon 设备; x86 = 传统 Win32
> Android: ARM32 = 中低端设备；ARM64 = 2019+ 旗舰；RISC-V = 开发板/实验
> RISC-V: Linux 上通过 QEMU/StarFive/VisionFive 开发板可用

---

## 核心模块

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 模块加载 | ✅ | ✅ | ✅ | ✅ |
| 配置管理 | ✅ | ✅ | ✅ | ✅ |
| 日志系统 | ✅ | ✅ | ✅ | ✅ |
| 事件总线 | ✅ | ✅ | ✅ | ✅ |
| 错误处理 | ✅ | ✅ | ✅ | ✅ |
| 路径工具 | ✅ | ✅ | ✅ | ✅ |
| 字符串处理 | ✅ | ✅ | ✅ | ✅ |

---

## 平台抽象层

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| OS 检测 | ✅ | ✅ | ✅ | ✅ |
| CPU 架构检测 | ✅ | ✅ | ✅ | ✅ |
| 系统信息 | ✅ | ✅ | ✅ | ✅ |
| CPU/内存/磁盘 | ✅ | ✅ | ✅ | ✅ |
| 进程管理 | ✅ | ✅ | ✅ | ✅ |
| 网络接口 | ✅ | ✅ | ✅ | ✅ |
| temp 目录 | ✅ | ✅ | ✅ | ✅ |
| home 目录 | ✅ | ✅ | ✅ | ✅ |
| 环境变量 | ✅ | ✅ | ✅ | ✅ |
| 电池信息 | ✅ (sysfs) | ✅ | ✅ (WMIC) | ✅ |
| URL 打开 | ✅ | ✅ | ✅ | ✅ (Termux) |
| 文件管理器 | ✅ | ✅ | ✅ | ✅ (Termux) |
| 终端打开 | ✅ | ✅ | ✅ | ✅ (Termux) |

---

## 存储层

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| SQLite 数据库 | ✅ | ✅ | ✅ | ✅ |
| 全文索引 (FTS5) | ✅ | ✅ | ✅ | ✅ |
| Maildir 创建 | ✅ | ✅ | ✅ | ✅ |
| Maildir 删除 | ✅ | ✅ | ✅ | ✅ |
| 文件同步 | ✅ | ✅ | ✅ | ✅ |
| 本地缓存 | ✅ | ✅ | ✅ | ✅ |

---

## 网络与加密

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| TCP Socket | ✅ | ✅ | ✅ | ✅ |
| TLS/SSL | ✅ | ✅ | ✅ | ✅ |
| Base64 | ✅ | ✅ | ✅ | ✅ |
| PGP | ✅ | ✅ | ✅ | ✅ |
| E2EE | ✅ | ✅ | ✅ | ✅ |
| OAuth 2.0 | ✅ | ✅ | ✅ | ✅ |

---

## 邮件协议

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| IMAP4 | ✅ | ✅ | ✅ | ✅ |
| SMTP | ✅ | ✅ | ✅ | ✅ |
| POP3 | ✅ | ✅ | ✅ | ✅ |
| MIME 编解码 | ✅ | ✅ | ✅ | ✅ |

> 协议基类已接入 XiYuanNetClient (ext.bindings)，使用真实 TCP/SSL 网络通信。
> IMAP: RFC 3501 命令集完整，含 CAPABILITY/LOGIN/SELECT/FETCH/STORE/SEARCH/EXPUNGE 等。
> SMTP: RFC 5321 命令集完整，含 EHLO/STARTTLS/AUTH/DATA/QUIT 等。
> POP3: RFC 1939 命令集完整，含 USER/PASS/STAT/LIST/RETR/DELE/QUIT 等。

---

## 通知系统

| 后端 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 终端模式 | ✅ | ✅ | ✅ | ✅ |
| libnotify | ✅ | — | — | — |
| dunst | ✅ | — | — | — |
| GNOME | ✅ | — | — | — |
| KDE | ✅ | — | — | — |
| osascript | — | ✅ | — | — |
| PowerShell Toast | — | — | ✅ | — |
| Termux API | — | — | — | ✅ |

---

## 用户界面

| 模式 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| GUI (GTK/Qt/Cocoa) | ⚠️ | ⚠️ | ⚠️ | — |
| TUI (XiYuanTUI) | ✅ | ✅ | ✅ | ⚠️ |
| CLI | ✅ | ✅ | ✅ | ⚠️ |

> GUI: 自动检测 lgi(GTK)/lqt(Qt)/cocoa 后端，不可用时回退 TUI。
> TUI: 基于 XiYuanTUI 框架，支持终端检测、彩色渲染、键盘事件循环。
> CLI: 基于 XiYuanCLI，支持命令注册、交互模式、批量执行、自动补全。
> Android: TUI/CLI 在 Termux 环境下可用。

---

## 插件系统

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 插件加载 | ✅ | ✅ | ✅ | ✅ |
| 插件沙箱 | ✅ | ✅ | ✅ | ✅ |
| 插件市场 | ✅ | ✅ | ✅ | ✅ |
| 插件注册表 | ✅ | ✅ | ✅ | ✅ |

---

## 其他模块

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 国际化 (i18n) | ✅ | ✅ | ✅ | ✅ |
| 拼写检查 | ⚠️ | ⚠️ | ⚠️ | ⚠️ |
| 搜索 | ⚠️ | ⚠️ | ⚠️ | ⚠️ |
| 模板引擎 | ✅ | ✅ | ✅ | ✅ |
| 导入导出 | ⚠️ | ⚠️ | ⚠️ | ⚠️ |
| 规则引擎 | ✅ | ✅ | ✅ | ✅ |
| 离线队列 | ✅ | ✅ | ✅ | ✅ |
| 性能优化 | ✅ | ✅ | ✅ | ✅ |

---

## C 扩展

| 扩展 | Linux | macOS | Windows | Android (NDK) |
|------|-------|-------|---------|---------------|
| xiyuan_socket | ✅ | ✅ | ✅ | ✅ |
| xiyuan_tls | ✅ | ✅ | ✅ | ✅ |
| xiyuan_hash | ✅ | ✅ | ✅ | ✅ |
| xiyuan_json | ✅ | ✅ | ✅ | ✅ |

> Android: 通过 NDK 交叉编译，在 Termux 中也可用 clang 本地编译

---

## C 扩展 — 架构支持

| 扩展 | x86_64 | x86 | ARM64 | ARM32 | RISC-V64 |
|------|--------|-----|-------|-------|----------|
| xiyuan_socket | ✅ | ✅ | ✅ | ✅ | ✅ |
| xiyuan_tls | ✅ | ✅ | ✅ | ✅ | ✅ |
| xiyuan_hash | ✅ | ✅ | ✅ | ✅ | ✅ |
| xiyuan_json | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## 已知限制

1. **GUI 原生后端**: 需要安装对应 Lua 绑定（lgi/lqt/cocoa），默认回退到 TUI 模式
2. **TUI 终端兼容**: 依赖 ANSI 转义序列，Windows cmd.exe 需 Windows Terminal 或 ConPTY
3. **协议层**: 依赖刚重构的 XiYuanNetClient，实际网络通信待集成测试验证
4. **Android 原生**: TUI/CLI 仅在 Termux 环境下可用，原生 APK 需额外 Java/Kotlin 封装
5. **RISC-V 32-bit**: 实验性支持，主要在 QEMU 中测试
6. **拼写检查/搜索/导入导出**: 核心算法已实现，端到端集成测试待完成

---

**文档版本**: 2.0
