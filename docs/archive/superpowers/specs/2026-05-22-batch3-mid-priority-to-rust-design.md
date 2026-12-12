# 第三批模块迁移至 Rust 设计规范（E2EE + 离线队列 + 清理向导）

> **已归档**（2026-12-12）：「2026-05 第三批模块（E2EE 协议 / 离线队列 / 清理向导）迁移至 Rust 设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

**版本**: V1.0
**日期**: 2026-05-22
**关联**: 平台层迁移规范 (2026-05-22)
**优先级**: 中（模块迁移清单 #5-7）

---

## 1. 问题陈述

三个中优先级模块，合计 3006 行 Lua，零外部调用方。

---

## 2. E2EE 协议层 → `rust/src/e2ee/`

### 现状

`XiYuanE2EE.lua` (1194行)：会话管理、票据管理、加密/解密消息、密钥交换协议编排。

### Rust 设计

```
rust/src/e2ee/
├── mod.rs      — OnceLock<RwLock<E2EEState>> + ext.e2ee.* 注册
├── session.rs  — 会话 CRUD、过期管理
└── protocol.rs — 加密/解密编排、票据签发/验证
```

### API: ext.e2ee.*

| 函数 | 说明 |
|------|------|
| `create_session(peer_id, algo)` | 创建加密会话 |
| `close_session(id)` | 关闭会话 |
| `encrypt(session_id, plaintext)` | 加密消息 |
| `decrypt(session_id, ciphertext)` | 解密消息 |
| `issue_ticket(session_id, type_)` | 签发票据 |
| `verify_ticket(ticket)` | 验证票据 |

**删除**: XiYuanE2EE.lua (1194行)  
**保留**: crypto/index.lua 移除 E2EE 条目

---

## 3. 离线队列 → `rust/src/offline/`

### 现状

`XiYuanOffline.lua` (924行)：操作入队/出队、网络状态检测、同步重试、优先级队列。

### Rust 设计

```
rust/src/offline/
├── mod.rs      — OnceLock<RwLock<OfflineQueue>> + ext.offline.* 注册
└── queue.rs    — 入队/出队/同步/重试/优先级排序
```

### API: ext.offline.*

| 函数 | 说明 |
|------|------|
| `enqueue(type_, params, priority?)` | 操作入队 |
| `dequeue()` | 取出最高优先级操作 |
| `peek()` | 查看下一个操作 |
| `sync(callback)` | 批量同步 |
| `retry(op_id)` | 重试失败操作 |
| `size()` | 队列大小 |
| `clear()` | 清空队列 |
| `set_network(status)` | 设置网络状态 |

**删除**: XiYuanOffline.lua (924行)  
**保留**: offline/index.lua 移除条目

---

## 4. 清理向导 → `rust/src/cleanup/`

### 现状

`XiYuanCleanupWizard.lua` (888行)：向导状态机、清理建议生成、大文件/旧邮件/去重检测。

### Rust 设计

```
rust/src/cleanup/
├── mod.rs      — 无状态函数（纯计算）+ ext.cleanup.* 注册
└── wizard.rs   — 向导步骤、清理建议生成
```

### API: ext.cleanup.*

| 函数 | 说明 |
|------|------|
| `analyze(mails, options)` | 分析邮件列表，返回建议 |
| `get_preset(preset_name)` | 获取预设参数 |
| `estimate_savings(suggestions)` | 估算可释放空间 |
| `start_wizard(preset)` | 开始向导会话 |
| `next_step()` | 下一向导步骤 |
| `get_suggestions()` | 获取当前建议 |

**删除**: XiYuanCleanupWizard.lua (888行)  
**保留**: tools/index.lua 移除条目

---

## 5. 总计

| 操作 | 行数 |
|------|------|
| 新增 e2ee/ (3 files) | ~350 |
| 新增 offline/ (2 files) | ~250 |
| 新增 cleanup/ (2 files) | ~250 |
| 修改 lib.rs + index.lua | ~30 |
| 删除 3 个 Lua 文件 | -3006 |
| **净变化** | **~-2126 行** |
