# Logto 架构解析与 XiYuanMailbox 借鉴报告

> **已归档**（2026-12-12）：2026-07-07 的阶段性分析报告，报告中的建议不代表都已落地；已采纳的部分见 [ADR-0014](../adr/0014-sentinel-security.md)。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)、[DOC_INVENTORY.md](../DOC_INVENTORY.md)

**报告编号**: XY-ARCH-2026-0707
**日期**: 2026-07-07
**分析对象**: [logto-io/logto](https://github.com/logto-io/logto) (master, 截至 2026-07-07)
**目标项目**: XiYuanMailbox V3.5.3 "Pearl"
**分析范围**: 核心架构、安全机制、插件系统、多租户、数据库设计

---

## 执行摘要

Logto 是现代开源身份与访问管理（IAM）基础设施，其架构设计围绕 **"安全优先、标准合规、扩展友好"** 三大原则展开。通过对其 21 个包（packages）的源码级解析，本报告识别出 **10 项可直接或间接借鉴至 XiYuanMailbox 的架构特性**，其中 **安全哨兵（Sentinel）系统、审计日志体系、RBAC 权限扩展** 为最高优先级建议。

---

## 第一章：Logto 核心架构机制解析

### 1.1 包分层架构（Monorepo 设计）

Logto 采用 pnpm workspace 管理的 Monorepo，共 21 个包，职责边界极其清晰：

| 包名 | 职责 | 技术栈 | 对 XiYuan 的映射 |
|------|------|--------|-----------------|
| `core` | OIDC Provider + Management API + 数据库层 | Node.js + Koa + Slonik (PostgreSQL) | Rust 宿主层 |
| `experience` | 终端用户登录/注册/ MFA UI | Vite + React SPA | Flutter UI 层 |
| `console` | 管理员配置后台 | React SPA | 设置页 (settings.dart) |
| `schemas` | 数据库 Schema + TS 类型生成 | SQL + TypeScript | 无（需补） |
| `connectors` | 50+ 身份源连接器（社交/邮件/短信/SSO） | 统一 npm 包模板 | WASM 插件系统 |
| `phrases` / `phrases-experience` | i18n 翻译键管理 | JSON 键值对 | `locale/` 目录 |
| `account` | 用户自助账户中心 | React SPA | 无 |
| `elements` | Web Components 通用组件 | Lit | 无 |
| `cli` | 命令行初始化/升级工具 | Node.js | Makefile + scripts |
| `api` | 公共 API 类型定义 | TypeScript | FRB 生成代码 |
| `tunnel` | 开发环境隧道 | Node.js | 无 |

**关键机制**：`core` 与 `experience` 完全解耦——`experience` 是独立部署的 SPA，通过标准 OIDC/OAuth 2.1 API 与 `core` 通信。这种 **"后端即服务 + 前端独立"** 的架构使得登录体验可以独立升级、独立定制品牌，而无需修改核心服务。

---

### 1.2 安全哨兵系统（Sentinel）—— 最核心借鉴点

Sentinel 是 Logto 安全架构中最精致的设计，位于 `packages/core/src/sentinel/` 目录。

#### 1.2.1 双组件架构

```
Sentinel 系统
├── BasicSentinel（基本哨兵）—— 失败尝试锁定
│   ├── 共享池（Pooled）：Password / VerificationCode / OneTimeToken
│   └── 隔离池（Isolated）：MfaTotp / WebAuthn / MfaBackupCode
└── MessageRateGuard（消息速率守卫）—— 成功发送速率限制
```

#### 1.2.2 BasicSentinel 实现原理

```typescript
// 核心决策逻辑（简化）
async decide(query): Promise<[decision, expiresAt]> {
  // 1. 检查是否已被锁定
  const blocked = await this.isBlocked(query);
  if (blocked) return blocked;

  // 2. 统计最近 1 小时内失败次数
  const failedAttempts = await countFailedInLastHour(query);
  const { maxAttempts, lockoutDuration } = await this.getPolicy();

  // 3. 如果当前失败 + 历史失败 >= maxAttempts → 锁定
  return failedAttempts + (currentIsFailed ? 1 : 0) >= maxAttempts
    ? [Blocked, now + lockoutDuration]
    : [Allowed, now];
}
```

**关键设计原则**：
- **"Fail Open"**：任何 Sentinel 内部异常（如数据库查询失败）都不应阻塞合法用户。代码中大量使用 `trySafe()` 包装，失败时返回 `undefined` 并放行。
- **池化隔离**：密码、验证码、一次性令牌共用同一锁定池（5 次失败/1 小时）；而 TOTP、WebAuthn、备份码各自独立池。这避免了 **跨阶段锁定**（MFA 反复失败导致无法登录）和 **跨因素锁定**（WebAuthn 失败阻塞 TOTP）。
- **目标规范化**：`normalizeRecipient()` 对邮箱统一小写、手机号统一 E.164 格式，防止通过大小写变化绕过限制。
- **SHA-256 目标哈希**：`targetHash = sha256(normalizedRecipient)`，保护用户标识隐私。

#### 1.2.3 MessageRateGuard 实现原理

```typescript
class MessageRateGuard {
  // 系统级、非租户可配置：防止验证码/邀请邮件被滥发
  async guard(action, recipient): Promise<void> {
    const targetHash = await sha256(normalizeRecipient(recipient));
    const count = await trySafe(queries.countActivities({
      targetHash, action,
      windowSeconds: this.policy.sendWindow  // 默认 1 小时
    }));

    if (count !== undefined && count >= this.policy.maxSendsPerRecipient) {
      throw new RequestError({ code: 'request.message_rate_limited', status: 429 });
    }
  }

  async record(action, recipient): Promise<void> {
    // 最佳 effort 记录成功发送，失败不影响发送流程
    await trySafe(queries.insertActivity({...}));
  }
}
```

**核心原则**：`guard` 在发送前检查，`record` 在发送后记录。即使记录失败，已发送的消息不会回滚（**不阻塞成功路径**）。

---

### 1.3 双层 RBAC 权限模型

Logto 实现了 OAuth 2.1 / OIDC 标准下的 RBAC，分为 **全局** 和 **组织** 两个层级：

#### 1.3.1 核心概念

| 概念 | 定义 | 对应 XiYuan 概念 |
|------|------|-----------------|
| API Resource | 受保护的 API/端点，由 URI 唯一标识（RFC 8707） | 插件能力模块 |
| Permission / Scope | 对 API Resource 的操作权（如 `mail:read`） | 插件权限名 |
| Role | 一组 Permission 的命名集合 | 无（需补） |
| Global Role | 租户级角色，跨所有组织生效 | 无 |
| Organization Role | 组织内角色，仅在该组织内生效 | 无 |

#### 1.3.2 三种使用模式

- **模式 1：全局 API Resource** — 产品级权限（如商店管理员读取所有订单）。
- **模式 2：组织非 API 权限** — 组织内 UI/功能控制（如能否邀请成员、能否查看账单），不通过 API 网关强制执行。
- **模式 3：组织级 API Resource** — 多租户 SaaS 平台，每个组织的数据和 API 独立授权。

---

### 1.4 连接器插件架构（Connectors）

Connectors 是 Logto 的扩展点，本质上是 **标准化接口的独立 npm 包**。

#### 1.4.1 统一包模板机制

```
packages/connectors/
├── templates/
│   ├── package.json          # 模板定义
│   ├── sync-preset.js        # 同步脚本：将所有 connector 的 package.json 非依赖字段替换为模板
│   └── 配置文件
├── connector-google/
├── connector-github/
├── connector-aliyun-sms/
├── ... (50+ 个)
```

**模板同步机制**：`pnpm i` 时触发 `templates/sync-preset.js`，检查所有 connector 的 `package.json` 是否包含意外键，并同步模板字段。这保证了 **50+ 个包的结构一致性**，避免 copy-paste drift。

#### 1.4.2 连接器类型

| 类型 | 示例 | 功能 |
|------|------|------|
| Social Connector | Google, GitHub, WeChat | 社交登录身份源 |
| Email Connector | SendGrid, Mailgun, Aliyun DM | 发送验证邮件 |
| SMS Connector | Twilio, Tencent SMS | 发送验证码短信 |
| SSO Connector | SAML, OIDC, Azure AD | 企业单点登录 |

每个 connector 实现统一的 `getUserInfo()` / `sendMessage()` 接口，core 通过动态加载 npm 包的方式集成。

---

### 1.5 多租户隔离机制

Logto Cloud 支持多租户，其隔离机制体现在 `packages/core/src/tenants/`：

```typescript
// Tenant.ts 核心结构
class Tenant {
  readonly id: string;                    // 租户 ID
  readonly envSet: EnvSet;              // 环境配置
  readonly queries: Queries;            // 数据库查询层（租户级）
  readonly libraries: Libraries;        // 业务逻辑层
  readonly sentinel: BasicSentinel;       // 每个租户独立哨兵
  readonly oidc: Provider;              // 每个租户独立 OIDC Provider
  readonly ssoConnectors: SsoConnector[]; // 租户级 SSO 配置
}
```

**关键设计**：
- **TenantContext**：每个 HTTP 请求通过中间件注入 `tenantContext`，后续所有数据库查询自动带 `tenant_id` 过滤。
- **数据库层隔离**：PostgreSQL schema 级隔离，每个租户有独立的数据库连接池配置。
- **Sentinel 隔离**：每个租户有独立的 `maxAttempts` 和 `lockoutDuration` 策略（通过 `sign_in_experiences` 表配置）。

---

### 1.6 数据库 Schema 与迁移设计

#### 1.6.1 表级模块化

```
packages/schemas/tables/
├── _before_all.sql          # 全局前置（创建 schema, extension）
├── _functions.sql           # 数据库函数
├── _after_each.sql          # 每个表创建后执行
├── _after_all.sql           # 全局后置（索引、触发器）
├── users.sql
├── applications.sql
├── roles.sql
├── scopes.sql
├── sentinel_activities.sql
├── organizations.sql
├── ... (50+ 个独立 .sql 文件)
```

**每个表一个文件**，包含 `create table` + `comment on` + 约束定义。这种粒度使得：
- 表结构变更 diff 清晰可读
- 代码审查时每个表独立评审
- 自动生成 TypeScript 类型时映射精确

#### 1.6.2 迁移系统（Alterations）

```
packages/schemas/alterations/
├── 1.0.0-1666940523-init.sql
├── 1.0.1-1666940524-add-passcode-table.sql
├── 1.2.0-1672140000-add-organization-tables.sql
└── ...
```

- 命名规范：`{version}-{timestamp}-{description}.sql`
- 支持 **up / down** 双向迁移
- 迁移状态记录在 `logto_configs` 表
- 支持 **幂等执行**（通过 `if not exists` 检查）

---

## 第二章：与 XiYuanMailbox 的架构对比

| 维度 | Logto | XiYuanMailbox V3.5.3 | 差距分析 |
|------|-------|---------------------|----------|
| **架构分层** | 后端(core) + 体验(experience) + 管理(console) 三独立 SPA | Rust 宿主 + Flutter UI 双层 | 已充分解耦，无需大改 |
| **安全锁定** | Sentinel 双组件（失败锁定 + 速率限制） | 无 | **关键缺失** |
| **审计日志** | `sentinel_activities` + `logs` 双表完整记录 | 无结构化审计表 | **需补** |
| **权限模型** | 双层 RBAC（全局 + 组织） | 插件 11 种固定权限 | 插件权限可扩展，但用户角色缺失 |
| **插件/扩展** | 50+ 连接器，统一 npm 包模板 | WASM 双轨插件（核心+第三方） | XiYuan 的 WASM 沙箱更先进，但模板机制不足 |
| **多账户** | 多租户（TenantContext） | 多邮箱账户（AccountService） | 数据隔离逻辑相似，但无安全策略隔离 |
| **数据库迁移** | 版本化 alterations（SQL 文件 + 时间戳） | redb 无版本迁移，schema 升级靠代码检测 | 需补结构化迁移 |
| **国际化** | phrases 包分离，运行时 key 查找 | `locale/` 目录 + Dart 硬编码 | 类似，但 Logto 更系统化 |
| **速率限制** | MessageRateGuard（发送前 guard + 发送后 record） | 无 | 邮件发送安全需补 |
| **Schema 类型生成** | SQL → TypeScript 自动生成 | 无 | 可从 redb schema 生成 Dart 类型 |

---

## 第三章：可借鉴特性建议（按优先级）

### 3.1 高优先级：安全哨兵与审计系统

#### 建议 1：引入 Sentinel 安全防护模块

**原理移植**：将 Logto 的 `BasicSentinel` 和 `MessageRateGuard` 理念移植至 Rust 层。

**具体实现**：

```rust
// rust/src/sentinel.rs
pub struct Sentinel {
    policy: SentinelPolicy,
    db: redb::Database,
}

pub struct SentinelPolicy {
    max_attempts: u32,        // 默认 5
    lockout_duration_min: u32, // 默认 60
    send_window_sec: u32,     // 默认 3600
    max_sends_per_recipient: u32, // 默认 10
}

impl Sentinel {
    // 检查目标是否被锁定（密码错误、IMAP 连接失败等）
    pub async fn is_blocked(
        &self,
        target: &str,           // 规范化后的邮箱/账户
        action: SentinelAction, // Password / ImapConnect / SmtpSend / PluginCall
    ) -> Result<Option<Instant>>;

    // 报告活动结果（成功/失败）
    pub async fn report_activity(
        &self,
        activity: ActivityReport,
    ) -> Result<SentinelDecision>;

    // 邮件发送速率守卫（发送前检查）
    pub async fn guard_send(&self, recipient: &str) -> Result<()>;

    // 记录成功发送（发送后记录）
    pub async fn record_send(&self, recipient: &str) -> Result<()>;
}
```

**适用场景**：
- IMAP/SMTP 账户密码错误次数限制（防暴力破解）
- 插件调用失败锁定（异常插件保护）
- 向同一收件人发送邮件速率限制（防误操作/恶意插件）
- 登录/解锁 Vault 的密码错误锁定

**存储设计**：在 redb 中新增 `sentinel_activities` 表，字段同 Logto：
- `id`, `target_hash`, `action`, `action_result`, `decision`, `decision_expires_at`, `created_at`

---

#### 建议 2：结构化审计日志（Audit Log）

Logto 的 `logs` 表 + `sentinel_activities` 表形成了完整的安全审计链。XiYuanMailbox 当前仅有 `tracing` 文件日志，缺乏结构化查询能力。

**建议新增**：

```rust
// rust/src/audit.rs
pub struct AuditLog {
    pub id: String,
    pub timestamp: u64,
    pub actor: Actor,           // User / Plugin / System
    pub action: AuditAction,    // MailRead / MailSend / PluginInstall / ConfigChange
    pub resource: String,       // mail_id / plugin_id / config_key
    pub result: AuditResult,    // Success / Failure / Denied
    pub details: serde_json::Value, // 扩展字段
    pub ip: Option<String>,
    pub user_agent: Option<String>,
}
```

**与 EventBus 的协同**：当前 EventBus 有 10 种事件类型，可以在事件发布时自动写入 `AuditLog`，形成 **"事件驱动 + 审计持久化"** 的双轨记录。

---

### 3.2 中优先级：权限扩展与插件模板

#### 建议 3：RBAC 扩展至用户角色

当前 XiYuanMailbox 的权限仅针对插件（11 种固定权限）。可借鉴 Logto 的 **Role + Permission** 模型，引入用户角色：

| 角色 | 权限集合 | 适用场景 |
|------|----------|----------|
| Owner | 全部 | 设备所有者 |
| Admin | mail.*, vault.read, plugin.install | 管理员 |
| User | mail.read, mail.send, plugin.use | 普通用户 |
| Guest | mail.read (limited) | 访客模式 |

**实现方式**：
- 在 `config/default.toml` 中定义角色模板
- 在 Vault 解锁时验证用户角色
- 插件权限声明从 `[[permissions]]` 扩展为 `[[permissions]]` + `[[roles]]` 关联

---

#### 建议 4：插件开发模板同步机制

Logto 的 `sync-preset.js` 解决了多包模板一致性问题。XiYuanMailbox 的插件开发也可借鉴：

```
XiYuanMailbox/
├── plugins/
│   └── templates/
│       ├── plugin.toml          # 模板
│       ├── Cargo.toml           # WASM 模板
│       └── sync-template.py     # 同步脚本
```

**同步脚本职责**：
- 检查 `plugins/` 目录下所有子目录的 `plugin.toml` 是否包含模板字段
- 自动同步版本号、字段格式、README 模板
- 验证 `id` 是否符合反向域名规范（≥3 段）

---

#### 建议 5：邮件发送速率限制（MessageRateGuard）

Logto 的 `MessageRateGuard` 可直接映射到 XiYuanMailbox 的 `smtp.rs` 模块：

```rust
// 在 api_send_mail 中插入守卫
pub async fn api_send_mail(request: SendMailRequest) -> Result<SendResult> {
    // 1. 检查收件人速率
    for recipient in &request.to {
        sentinel.guard_send(SentinelAction::SmtpSend, recipient).await?;
    }

    // 2. 执行 SMTP 发送
    let result = smtp_client.send(request).await?;

    // 3. 记录成功发送（最佳 effort，不阻塞）
    for recipient in &request.to {
        let _ = sentinel.record_send(SentinelAction::SmtpSend, recipient).await;
    }

    Ok(result)
}
```

**默认策略**：单收件人 1 小时内最多 50 封（可配置）。

---

### 3.3 低优先级/互补性特性

#### 建议 6：数据库 Schema 版本化迁移

当前 XiYuanMailbox 使用 redb，无结构化迁移。可借鉴 Logto 的 alterations 命名规范：

```
rust/src/storage/migrations/
├── 3.5.0-20250601-init.rs
├── 3.5.1-20250615-add-sentinel-table.rs
├── 3.5.3-20260707-add-audit-log.rs
└── migration.rs          # 迁移执行器
```

**实现要点**：
- 在 redb 中存储 `__schema_version__` 键值
- 启动时检测版本，按序执行缺失的迁移
- 每个迁移文件实现 `up()` 和 `down()`（或标记为不可逆）
- 迁移在 Write Actor 线程中串行执行，避免并发冲突

---

#### 建议 7：Hooks / Webhook 触发系统

Logto 的 `hooks` 表允许配置事件触发的外部 HTTP 调用。XiYuanMailbox 可引入轻量版：

```toml
# XiYuan.toml
[[hooks]]
event = "MailReceived"
condition = "from.contains('alert@')"
url = "https://my-automation.com/webhook"
method = "POST"
headers = { "Authorization" = "Bearer xxx" }
```

**实现方式**：在 EventBus 消费者中增加 Hook 消费者，匹配事件类型和条件后发送 HTTP 请求。权限需 `network` 级别。

---

#### 建议 8：Experience 层进一步分离（❌ 已排除）

~~Logto 将 `experience` 完全独立为 Vite SPA，通过标准 API 通信。XiYuanMailbox 的 Flutter UI 已具备此特性，但可进一步将以下功能独立为 **WebView 内嵌组件**：~~
~~- 插件商店（当前 `plugin_store_service.dart`）→ 独立 Web 组件，支持实时预览~~
~~- 账户注册/设置向导 → 独立 React/Vue 组件，便于快速迭代~~
~~- 邮件模板编辑器 → 独立编辑器，与 Rust 模板引擎通过 API 通信~~

**排除原因**：WebView 内嵌组件在 Android 与 iOS 端实现困难（性能、安全沙箱、与原生层通信复杂度），不符合 XiYuanMailbox 跨平台原生策略。保持 Flutter 统一 UI 层。

---

#### 建议 9：Schema 类型自动生成

Logto 的 `schemas` 包从 SQL 自动生成 TypeScript 类型。XiYuanMailbox 可反向操作：
- 从 redb 的 Rust 结构体生成 Dart 数据类（用于 FRB 通信）
- 从 `plugin.toml` 的 schema 生成 Rust 解析代码和 Dart 模型

**工具链**：在 `build.rs` 中增加代码生成步骤，使用 `quote` + `syn`  crate 生成样板代码。

---

#### 建议 10：国际化（i18n）运行时键查找

当前 XiYuanMailbox 的 `locale/` 是静态 JSON 文件，Dart 端硬编码键。可借鉴 Logto 的 `phrases` 包：
- 将翻译键管理独立为 `locale/` 包（纯 JSON）
- Flutter 端通过运行时 `LocaleKey.resolve(key)` 查找，支持热更新
- 缺失键自动 fallback 到 `en_US`，并在 debug 模式下标记

---

## 第四章：实施路径建议

### 4.1 阶段划分

| 阶段 | 周期 | 内容 | 产出 |
|------|------|------|------|
| **Phase 1** | 2-3 周 | Sentinel 模块 + `sentinel_activities` 表 | `rust/src/sentinel/` + 10 个测试 |
| **Phase 2** | 2 周 | 审计日志系统 + EventBus 集成 | `rust/src/audit.rs` + 查询 API |
| **Phase 3** | 3-4 周 | 邮件发送速率限制 + IMAP 登录失败锁定 | Sentinel 扩展到协议层 |
| **Phase 4** | 2 周 | 插件模板同步脚本 + 文档 | `scripts/sync-plugin-template.py` |
| **Phase 5** | 4-6 周 | 用户 RBAC 角色 + Vault 角色验证 | 配置扩展 + UI 角色选择 |
| **Phase 6** | 3-4 周 | 数据库迁移系统 + redb schema 版本 | `rust/src/storage/migration.rs` |

### 4.2 技术约束适配

| Logto 技术 | XiYuan 替代方案 | 说明 |
|-----------|---------------|------|
| PostgreSQL + Slonik | redb + Write Actor | 已存在，Sentinel 查询需适配 KV 模式 |
| Node.js 类 | Rust 结构体 + trait | Sentinel 抽象为 Rust trait |
| TypeScript 类型生成 | Rust macro / build.rs | 代码生成在编译期完成 |
| npm 包模板 | Python 同步脚本 | 开发工具链不同，目标一致 |

### 4.3 测试策略

Sentinel 和审计系统需要严格测试：
- **并发测试**：模拟多线程同时报告失败，验证锁定不竞争
- **时钟漂移测试**：`decision_expires_at` 在系统时间回拨时的行为
- **Fail Open 测试**：模拟数据库不可用，验证合法用户不被阻塞
- **边界测试**：恰好在 `max_attempts` 阈值时的行为（第 4 次失败和第 5 次失败）

---

## 附录：关键文件索引

| Logto 文件 | 功能 | 对应 XiYuan 建议 |
|-----------|------|-----------------|
| `packages/core/src/sentinel/basic-sentinel.ts` | 失败尝试锁定 | 建议 1 |
| `packages/core/src/sentinel/message-rate-guard.ts` | 发送速率限制 | 建议 1, 5 |
| `packages/schemas/tables/sentinel_activities.sql` | 审计表 Schema | 建议 1, 2 |
| `packages/schemas/tables/roles.sql` | 角色表 | 建议 3 |
| `packages/schemas/tables/users.sql` | 用户表 | 建议 3 |
| `packages/schemas/alterations/` | 迁移目录 | 建议 6 |
| `packages/connectors/templates/sync-preset.js` | 模板同步 | 建议 4 |
| `packages/core/src/tenants/Tenant.ts` | 多租户上下文 | ~~建议 8~~（已排除） |
| `packages/schemas/tables/hooks.sql` | Webhook 表 | 建议 7 |
| `packages/phrases/src/` | 国际化键 | 建议 10 |

---

*报告完成。分析基于 Logto 公开源码与文档，所有引用均可追溯至 GitHub 仓库及 docs.logto.io。*
