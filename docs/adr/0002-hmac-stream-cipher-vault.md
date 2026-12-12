# ADR-0002: Vault 使用 HMAC-SHA256 流密码加密

> **历史记录**（核对 2026-12-12）：本 ADR 记录当时的设计决策，文中结构与数字不代表现状。
> **现状入口**：[../ARCHITECTURE.md](../ARCHITECTURE.md)（当前 Vault 加密方案见 `rust/src/vault.rs`）；安全相关决策见 [./0014-sentinel-security.md](./0014-sentinel-security.md)。
> **需复核**（2026-12-12）：下方「状态」行仍写「计划迁移到 AES-256-GCM」，但 `rust/src/vault.rs` 已是 AES-256-GCM（PBKDF2-HMAC-SHA256 600,000 轮派生 + `Aes256Gcm`）。按「不改决策正文」保留原文，现状以源码为准。

**日期:** 2026-05-14  
**状态:** 已采纳，计划迁移到 AES-256-GCM

## 背景

密钥金库 (Vault) 需要加密存储用户的第三方 API Key（OpenAI、DeepSeek 等）。加密方案需要在 Rust 生态中自主实现，不引入额外 C 依赖以确保跨平台编译（ARM64 / RISC-V）。

## 决策

采用 **HMAC-SHA256 流密码 + HMAC-SHA256 认证标签**：

```
1. 密钥派生: K = PBKDF2-HMAC-SHA256(master_password, salt, 100,000 轮)
2. 加密: cipher = plain XOR HMAC(K, nonce || counter)
3. 认证: tag = HMAC(K, "xiyuan-vault" || nonce || cipher)
4. 存储: salt(16) || nonce(16) || cipher(N) || tag(32)
```

## 拒绝的替代方案

### AES-256-GCM

- 优势：行业标准，硬件加速（AES-NI），认证加密一体化
- 劣化：需要 `aes-gcm` crate，额外依赖链可能影响 RISC-V 交叉编译
- 状态：**计划迁移**——当前 HMAC 方案在纯本地存储场景下安全等价位足够，AES-GCM 迁移已列入技术路线

### ChaCha20-Poly1305

- 优势：纯软件实现高效，无 AES-NI 依赖，适合 RISC-V
- 劣化：需要额外 crate，与 AES-GCM 同样面临依赖管理问题
- 状态：如果 AES-GCM 在 RISC-V 上性能不足，作为备选方案

### 纯 XOR（无认证标签）

- 优势：最简单
- 劣化：无篡改检测——攻击者可修改密文而不被发现。**不可接受。**

## 后果

### 优势
- 零额外依赖：仅使用项目已有的 `hmac` + `sha2` crate
- 所有目标平台（x86_64 / ARM64 / RISC-V）编译通过
- HMAC-SHA256 的输出 32 字节恰好匹配 AES-256 密钥长度——迁移路径平滑

### 代价
- 缺少硬件加速，加密大文件时性能低于 AES-GCM
- 非标准方案——安全审计时需额外解释
- 流密码 XOR 模式需要自行管理 nonce 不重复

### 迁移路径
当 `aes-gcm` crate 在所有目标平台的交叉编译验证通过后，新建 ADR 记录迁移方案（密钥格式兼容，可无缝切换）。
