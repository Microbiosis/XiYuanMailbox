# XiYuan Mailbox v3.0 - 开发进度

> 潮汐之源，连接无限
>
> 最后更新: 2024年

---

## 项目概述

| 项目 | 内容 |
|------|------|
| 项目名 | XiYuan Mailbox (汐源邮箱) |
| 版本 | v3.0 |
| 定位 | 跨平台原生桌面邮件系统 |
| 技术栈 | Lua 5.5 + C/C++ |
| 架构 | 分层模块化 |
| 状态 | 🟢 Phase 1 完成 |

---

## V1/V2 旧版本分析

> 详细分析见 `docs/V1_V2_DETAILED_ANALYSIS.md`

### 可复用模块统计

| 层级 | 可复用度 | 主要模块 |
|------|----------|----------|
| 协议层 | ⭐⭐⭐⭐⭐ | IMAP, SMTP, OAuth2 |
| 加密层 | ⭐⭐⭐⭐⭐ | E2EE, Base64, Armor |
| 工具层 | ⭐⭐⭐⭐ | 字符串、表格、路径、时间 |
| 存储层 | ⭐⭐⭐⭐ | 数据库、索引、缓存 |
| 服务层 | ⭐⭐⭐ | 账户、邮件、搜索 |
| UI 层 | ⭐⭐ | 布局参考，代码不可复用 |

### V1/V2 问题清单 (共 15 项)

| ID | 问题 | 来源 | 严重性 |
|----|------|------|--------|
| V1-01 | 命名大小写不统一 | V1 | 高 |
| V1-02 | lib/ 与 core/ 边界不清 | V1 | 中 |
| V1-03 | 文件名冗余命名 | V1 | 低 |
| V2-01 | 路径冗余 a/a/ 结构 | V2 | 高 |
| V2-02 | 文件名冗余 a_a_*.lua | V2 | 高 |
| V2-03 | 子目录与父目录同名 | V2 | 中 |
| V2-04 | 同义模块重复 | V2 | 高 |
| V2-05 | 层级命名不统一 | V2 | 中 |
| V2-06 | 目录嵌套超过 3 层 | V2 | 高 |
| V2-07 | 模块重复 (cache) | V2 | 中 |
| V2-08 | UI 模块分散 | V2 | 低 |
| V2-09 | 协议与服务边界不清 | V2 | 中 |
| V2-10 | 循环依赖 | V2 | 高 |
| V2-11 | 硬编码路径 | V2 | 中 |
| V2-12 | 模块耦合紧密 | V2 | 中 |

---

## 阶段进度

### Phase 0: 项目规划 ✅

| 任务 | 状态 | 备注 |
|------|------|------|
| 项目方案文档 | ✅ 完成 | `docs/XiYuanPlan_v3.0.md` |
| 进度追踪文档 | ✅ 完成 | 本文档 |
| 目录结构设计 | ✅ 完成 | 符合规范 |
| 命名规范确认 | ✅ 完成 | XiYuan 前缀 |
| 技术选型确认 | ✅ 完成 | Lua 5.5 + C 扩展 |
| 旧版本分析 | ✅ 完成 | `docs/V1_V2_DETAILED_ANALYSIS.md` |

### Phase 1: 基础框架 ✅

| 任务 | 状态 | 文件 |
|------|------|------|
| 项目结构搭建 | ✅ 完成 | - |
| XiYuanApp 主入口 | ✅ 完成 | `src/xiyan/init.lua` |
| XiYuanConfig 配置模块 | ✅ 完成 | `src/xiyan/core/XiYuanConfig.lua` |
| XiYuanLog 日志模块 | ✅ 完成 | `src/xiyan/core/XiYuanLog.lua` |
| XiYuanEvent 事件系统 | ✅ 完成 | `src/xiyan/core/XiYuanEvent.lua` |
| XiYuanUtils 工具函数 | ✅ 完成 | `src/xiyan/core/XiYuanUtils.lua` |
| XiYuanError 错误处理 | ✅ 完成 | `src/xiyan/core/XiYuanError.lua` |
| 核心模块索引 | ✅ 完成 | `src/xiyan/core/index.lua` |
| UI 应用框架 | ✅ 完成 | `src/xiyan/ui/` |
| 配置文件 | ✅ 完成 | `config/default.toml` |
| 主题配置 | ✅ 完成 | `config/themes/` |
| V3 自检 | ✅ 通过 | 无冗余、无超深嵌套 |

### Phase 2: 协议层 (高优先级)

| 任务 | 状态 | 来源 | 备注 |
|------|------|------|------|
| XiYuanIMAP 客户端 | ⬜ 待开发 | V2 复用 | IMAP4rev1 |
| XiYuanSMTP 客户端 | ⬜ 待开发 | V2 复用 | SMTP + MIME |
| XiYuanPOP3 客户端 | ⬜ 待开发 | V2 复用 | POP3 |
| XiYuanOAuth2 认证 | ⬜ 待开发 | V2 复用 | OAuth 2.0 |

### Phase 3: 加密层 (高优先级)

| 任务 | 状态 | 来源 | 备注 |
|------|------|------|------|
| XiYuanBase64 编解码 | ⬜ 待开发 | V2 复用 | RFC 4648 |
| XiYuanE2EE 端到端加密 | ⬜ 待开发 | V2 复用 | PGP |
| XiYuanArmor ASCII Armor | ⬜ 待开发 | V2 复用 | PGP armor |
| XiYuanTLS TLS 封装 | ⬜ 待开发 | V2 复用 | OpenSSL |
| XiYuanKey 密钥管理 | ⬜ 待开发 | V2 复用 | 密钥环 |

### Phase 4: 存储层 (中优先级)

| 任务 | 状态 | 来源 | 备注 |
|------|------|------|------|
| XiYuanDB 数据库 | ⬜ 待开发 | V2 复用 | SQLite |
| XiYuanIndex 索引 | ⬜ 待开发 | V2 复用 | 全文索引 |
| XiYuanCache 缓存 | ⬜ 待开发 | V2 复用 | 多级缓存 |
| XiYuanMaildir 格式 | ⬜ 待开发 | 新实现 | Maildir |

### Phase 5: UI 框架 (待定)

| 任务 | 状态 | 来源 | 备注 |
|------|------|------|------|
| XiYuanGUI 原生界面 | ⬜ 待开发 | 新实现 | Proton Mail 风格 |
| XiYuanTUI 终端界面 | ⬜ 待开发 | 新实现 | LPeg + CDK |
| XiYuanTheme 主题系统 | ⬜ 待开发 | 新实现 | 月光 + 海洋 |
| XiYuanPlugin 插件系统 | ⬜ 待开发 | 新实现 | 钩子系统 |

---

## 项目自检结果

| 检查项 | 状态 | 说明 |
|--------|------|------|
| 目录嵌套 ≤ 3 层 | ✅ 通过 | 最大深度: 3 层 |
| 无路径冗余 | ✅ 通过 | 禁止 a/a/ 结构 |
| 无文件名冗余 | ✅ 通过 | 禁止 a_a_*.lua |
| 命名风格一致 | ✅ 通过 | XiYuan 前缀 |

---

## 里程碑

| 里程碑 | 目标 | 状态 | 完成日期 |
|--------|------|------|----------|
| M0 | 项目规划完成 | ✅ | 2024 |
| M1 | 可运行核心 | ✅ | 2024 |
| M2 | IMAP/SMTP 同步 | ⬜ | - |
| M3 | 本地存储 | ⬜ | - |
| M4 | 加密通讯 | ⬜ | - |
| M5 | TUI 可用 | ⬜ | - |
| M6 | GUI 可用 | ⬜ | - |
| M7 | 正式发布 | ⬜ | - |

---

## 测试统计

| 阶段 | 单元测试 | 集成测试 | 状态 |
|------|----------|----------|------|
| Phase 0 | 0 | 0 | ✅ |
| Phase 1 | 0 | 0 | ✅ |
| Phase 2 | - | - | ⬜ |
| Phase 3 | - | - | ⬜ |
| Phase 4 | - | - | ⬜ |
| Phase 5 | - | - | ⬜ |
| **总计** | **0** | **0** | - |

---

## 下一步行动

### 立即执行 (Phase 2)
- [ ] 移植 V2 IMAP 客户端到 `src/xiyan/protocol/XiYuanIMAP.lua`
- [ ] 移植 V2 SMTP 客户端到 `src/xiyan/protocol/XiYuanSMTP.lua`
- [ ] 移植 V2 OAuth2 到 `src/xiyan/protocol/XiYuanOAuth2.lua`

### 高优先级 (Phase 3)
- [ ] 移植 V2 Base64 到 `src/xiyan/crypto/XiYuanBase64.lua`
- [ ] 移植 V2 E2EE 到 `src/xiyan/crypto/XiYuanE2EE.lua`
- [ ] 移植 V2 Armor 到 `src/xiyan/crypto/XiYuanArmor.lua`

### 中优先级 (Phase 4)
- [ ] 移植 V2 数据库到 `src/xiyan/storage/XiYuanDB.lua`
- [ ] 移植 V2 索引到 `src/xiyan/storage/XiYuanIndex.lua`

---

> **汐源邮箱 v3.0**
>
> 潮汐之源，连接无限
