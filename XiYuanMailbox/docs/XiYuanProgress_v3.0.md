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
> 功能对比见 `docs/V2_V3_FEATURE_COMPARISON.md`

### V2 功能覆盖率

| 层级 | 覆盖率 | 质量 | V3 策略 |
|------|--------|------|----------|
| 协议层 | 95% | ⭐⭐⭐⭐ | 直接复用 |
| 加密层 | 90% | ⭐⭐⭐⭐⭐ | 直接复用 |
| 存储层 | 85% | ⭐⭐⭐⭐ | 复用 + 增强 |
| 服务层 | 75% | ⭐⭐⭐ | 复用 + 过滤器 |
| UI 层 | 60% | ⭐⭐⭐ | 全新实现 |

### V2 缺失功能 (V3 新增)

| 优先级 | 功能数 | 代表功能 |
|--------|--------|----------|
| 高 | 10 | 线程视图、离线支持、多窗口 |
| 中 | 9 | Gmail标签、批量操作、附件预览 |
| 低 | 7 | S/MIME、拼写检查、模板 |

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
| 功能对比分析 | ✅ 完成 | `docs/V2_V3_FEATURE_COMPARISON.md` |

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

### Phase 2: 协议层 (复用 V2)

| 任务 | 状态 | 来源 | 优先级 |
|------|------|------|--------|
| XiYuanIMAP 客户端 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanSMTP 客户端 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanPOP3 客户端 | ⬜ 待开发 | V2 复用 | P1 |
| XiYuanOAuth2 认证 | ⬜ 待开发 | V2 复用 | P0 |
| **线程视图支持** | ⬜ 新增 | 新功能 | P0 |
| **Gmail 标签支持** | ⬜ 新增 | 新功能 | P1 |
| SMTP 模板增强 | ⬜ 新增 | 新功能 | P2 |

### Phase 3: 加密层 (复用 V2)

| 任务 | 状态 | 来源 | 优先级 |
|------|------|------|--------|
| XiYuanBase64 编解码 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanE2EE 端到端加密 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanArmor ASCII Armor | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanTLS TLS 封装 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanKey 密钥管理 | ⬜ 待开发 | V2 复用 | P0 |
| **TLS 1.3 完整支持** | ⬜ 新增 | 新功能 | P0 |
| S/MIME 支持 | ⬜ 新增 | 新功能 | P3 |

### Phase 4: 存储层 (复用 V2 + 增强)

| 任务 | 状态 | 来源 | 优先级 |
|------|------|------|--------|
| XiYuanDB 数据库 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanIndex 索引 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanCache 缓存 | ⬜ 待开发 | V2 复用 | P1 |
| XiYuanMaildir 格式 | ⬜ 待开发 | V2 复用 | P1 |
| **离线缓存** | ⬜ 新增 | 新功能 | P0 |
| **冲突处理** | ⬜ 新增 | 新功能 | P0 |
| **数据库迁移系统** | ⬜ 新增 | 新功能 | P0 |

### Phase 5: 服务层 (复用 V2 + 增强)

| 任务 | 状态 | 来源 | 优先级 |
|------|------|------|--------|
| XiYuanAccount 账户 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanMail 邮件 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanContact 联系人 | ⬜ 待开发 | V2 复用 | P1 |
| XiYuanSync 同步 | ⬜ 待开发 | V2 复用 | P0 |
| XiYuanSearch 搜索 | ⬜ 待开发 | V2 复用 | P0 |
| **高级搜索** | ⬜ 新增 | 新功能 | P0 |
| **过滤器规则** | ⬜ 新增 | 新功能 | P1 |
| **搜索历史** | ⬜ 新增 | 新功能 | P2 |
| **自动标签** | ⬜ 新增 | 新功能 | P2 |
| **批量操作** | ⬜ 新增 | 新功能 | P1 |

### Phase 6: UI 框架 (全新实现)

| 任务 | 状态 | 来源 | 优先级 |
|------|------|------|--------|
| XiYuanGUI 原生界面 | ⬜ 待开发 | 新实现 | P0 |
| XiYuanTUI 终端界面 | ⬜ 待开发 | 新实现 | P1 |
| XiYuanTheme 主题系统 | ⬜ 待开发 | 新实现 | P0 |
| XiYuanPlugin 插件系统 | ⬜ 待开发 | 新实现 | P2 |
| **多窗口支持** | ⬜ 新增 | 新功能 | P0 |
| **通知系统** | ⬜ 新增 | 新功能 | P0 |
| **富文本编辑器** | ⬜ 新增 | 新功能 | P0 |
| **Markdown 支持** | ⬜ 新增 | 新功能 | P0 |
| **附件预览** | ⬜ 新增 | 新功能 | P1 |
| **联系人头像** | ⬜ 新增 | 新功能 | P2 |
| **签名管理** | ⬜ 新增 | 新功能 | P1 |

### Phase 7: C 扩展 (复用 V2 + 增强)

| 任务 | 状态 | 来源 | 优先级 |
|------|------|------|--------|
| xiyuan_json | ⬜ 待开发 | V2 复用 | P0 |
| xiyuan_socket | ⬜ 待开发 | V2 复用 | P0 |
| xiyuan_tls | ⬜ 待开发 | V2 复用 | P0 |
| **xiyuan_hash** (SHA/MD5) | ⬜ 新增 | 新功能 | P1 |
| **xiyuan_regex** (PCRE) | ⬜ 新增 | 新功能 | P2 |
| Base64 C 重写 | ⬜ 新增 | 新功能 | P1 |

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
| M2 | 协议层完成 | ⬜ | - |
| M3 | 加密层完成 | ⬜ | - |
| M4 | 存储层完成 | ⬜ | - |
| M5 | 服务层完成 | ⬜ | - |
| M6 | UI 框架完成 | ⬜ | - |
| M7 | C 扩展完成 | ⬜ | - |
| M8 | 测试完成 | ⬜ | - |
| M9 | 正式发布 | ⬜ | - |

---

## 功能优先级清单

### P0 - 必须实现 (核心功能)

| # | 功能 | 所属阶段 | 说明 |
|---|------|----------|------|
| 1 | IMAP 客户端 | Phase 2 | 邮件同步核心 |
| 2 | SMTP 客户端 | Phase 2 | 邮件发送核心 |
| 3 | OAuth2 认证 | Phase 2 | 现代认证 |
| 4 | E2EE 加密 | Phase 3 | 安全核心 |
| 5 | TLS 封装 | Phase 3 | 传输安全 |
| 6 | 数据库存储 | Phase 4 | 数据持久化 |
| 7 | 离线缓存 | Phase 4 | 无网可用 |
| 8 | 冲突处理 | Phase 4 | 多设备同步 |
| 9 | 同步服务 | Phase 5 | 数据同步 |
| 10 | 搜索服务 | Phase 5 | 内容检索 |
| 11 | GUI 界面 | Phase 6 | 用户界面 |
| 12 | 主题系统 | Phase 6 | 汐源特色 |
| 13 | 线程视图 | Phase 2 | 会话分组 |
| 14 | 通知系统 | Phase 6 | 新邮件提醒 |
| 15 | 多窗口 | Phase 6 | 并行操作 |

### P1 - 应该实现 (重要功能)

| # | 功能 | 所属阶段 |
|---|------|----------|
| 1 | Gmail 标签支持 | Phase 2 |
| 2 | 高级搜索 | Phase 5 |
| 3 | 过滤器规则 | Phase 5 |
| 4 | 批量操作 | Phase 5 |
| 5 | 富文本编辑 | Phase 6 |
| 6 | Markdown 支持 | Phase 6 |
| 7 | 附件预览 | Phase 6 |
| 8 | 签名管理 | Phase 6 |
| 9 | 数据库迁移 | Phase 4 |
| 10 | 联系人管理 | Phase 5 |

### P2 - 可以实现 (增强功能)

| # | 功能 | 所属阶段 |
|---|------|----------|
| 1 | 搜索历史 | Phase 5 |
| 2 | 自动标签 | Phase 5 |
| 3 | 联系人头像 | Phase 6 |
| 4 | 附件拖放 | Phase 6 |
| 5 | 右键菜单 | Phase 6 |
| 6 | 插件系统 | Phase 6 |
| 7 | 拼写检查 | Phase 6 |
| 8 | 导入/导出 | Phase 5 |
| 9 | 账户备份 | Phase 5 |
| 10 | Base64 C 重写 | Phase 7 |

### P3 - 可选实现 (高级功能)

| # | 功能 | 所属阶段 |
|---|------|----------|
| 1 | S/MIME 支持 | Phase 3 |
| 2 | 自动转发 | Phase 5 |
| 3 | 假期回复 | Phase 5 |
| 4 | 自定义主题 | Phase 6 |
| 5 | 邮件模板 | Phase 6 |
| 6 | PCRE 正则 | Phase 7 |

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
| Phase 6 | - | - | ⬜ |
| Phase 7 | - | - | ⬜ |
| **总计** | **0** | **0** | - |

---

## 下一步行动

### 立即执行 (Phase 2 - 协议层)

- [ ] 移植 V2 IMAP 客户端到 `src/xiyan/protocol/XiYuanIMAP.lua`
- [ ] 移植 V2 SMTP 客户端到 `src/xiyan/protocol/XiYuanSMTP.lua`
- [ ] 移植 V2 OAuth2 到 `src/xiyan/protocol/XiYuanOAuth2.lua`
- [ ] 新增线程视图支持
- [ ] 新增 Gmail 标签支持

### 高优先级 (Phase 3 - 加密层)

- [ ] 移植 V2 E2EE 到 `src/xiyan/crypto/XiYuanE2EE.lua`
- [ ] 移植 V2 Armor 到 `src/xiyan/crypto/XiYuanArmor.lua`
- [ ] 移植 V2 Base64 到 `src/xiyan/crypto/XiYuanBase64.lua`
- [ ] 移植 V2 TLS 到 `src/xiyan/crypto/XiYuanTLS.lua`
- [ ] 增强 TLS 1.3 支持

---

> **汐源邮箱 v3.0**
>
> 潮汐之源，连接无限
