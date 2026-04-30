# 汐源邮箱 2.0.1-alpha 发布说明

## 版本信息

- **版本**: 2.0.1-alpha
- **发布日期**: 2024-XX-XX
- **许可证**: Apache License 2.0

## 简介

汐源邮箱 - 安全可靠的电子邮件客户端 是一款基于 Lua 5.5 的现代电子邮件客户端，具有以下特点：

- 跨平台支持 (Linux / macOS / Windows)
- 简洁高效的终端界面 (TUI)
- 功能完整的桌面界面 (Desktop)
- 安全可靠的邮件同步
- 支持 IMAP / SMTP / POP3 协议
- OAuth 认证支持
- TLS/SSL 加密通信
- 本地邮件缓存
- 强大的搜索功能
- 隐私保护（追踪器阻止、钓鱼检测）

## 系统要求

| 组件 | 要求 |
|------|------|
| Lua | 5.5.0+ |
| OpenSSL | 1.1.0+ |
| 内存 | 最低 512MB，推荐 2GB+ |
| 磁盘 | 500MB 可用空间 |

## 安装说明

### Linux / macOS

```bash
# 解压安装包
tar -xzf xiyuan-mailbox-2.0.1-alpha.tar.gz

# 运行安装脚本
cd xiyuan-release
./scripts/setup.sh

# 或者手动安装
sudo cp -r src/* /usr/local/lib/xiyuan/
sudo cp -r ext/* /usr/local/lib/xiyuan/ext/
sudo ln -s /usr/local/lib/xiyuan/src/init.lua /usr/local/bin/xiyuan
```

### Windows

```powershell
# 解压安装包
Expand-Archive xiyuan-mailbox-2.0.1-alpha.tar.gz

# 运行安装脚本
.\setup.ps1
```

## 快速开始

```bash
# 启动汐源邮箱
xiyuan

# 或指定配置文件
xiyuan --config /path/to/config.toml
```

## 主要更新

### 新增功能

- **C 扩展模块**：完整的原生扩展实现
  - `xiyuan_socket` - 网络 Socket 支持
  - `xiyuan_tls` - TLS/SSL 加密通信
  - `xiyuan_json` - JSON 编解码
  - `xiyuan_regex` - 正则表达式
  - `xiyuan_thread` - 多线程支持
  - `xiyuan_dns` - DNS 解析
  - `xiyuan_fs` - 文件系统操作

- **测试框架**：完整的单元测试和集成测试
  - 核心模块测试
  - C 扩展测试
  - 协议层测试
  - 服务层测试

### 改进

- 目录结构重组，符合 v2_plan.md 规范
- C 扩展编译系统优化
- 平台兼容性改进

## 已知问题

- 部分功能仍在开发中
- GUI 界面部分功能未完善
- 文档仍在更新中

## 下载

| 文件 | 大小 | SHA256 |
|------|------|--------|
| xiyuan-mailbox-2.0.1-alpha.tar.gz | 28 MB | `6b1483575721c38658d5815afd3f5f66490c755e494defb4a8028bd0e4977954` |

## 反馈与支持

- 问题反馈：https://github.com/xiyuan/xiyuan-mailbox/issues
- 文档：https://github.com/xiyuan/xiyuan-mailbox/wiki

---

# 汐源邮箱 2.0.0 发布说明

## 版本信息

- **版本**: 2.0.0
- **发布日期**: 2026-04-30
- **许可证**: MIT

## 简介

汐源邮箱 v2.0.0 是首个正式版本，带来了完整的 TUI 和 Desktop 双界面支持。

## 主要功能

- 跨平台支持 (Linux / macOS / Windows)
- 简洁高效的终端界面 (TUI)
- 功能完整的桌面界面 (Desktop)
- IMAP / SMTP / POP3 协议支持
- OAuth 2.0 认证
- 本地邮件缓存
- 全文搜索
- 隐私保护

## 下载

| 文件 | 大小 | SHA256 |
|------|------|--------|
| xiyuan-mailbox-2.0.0-linux-x64.tar.gz | 308 KB | `3e42be09c8a253a042702c12a4642b2bc0a933294e7b62db02696e3f47002f95` |
| xiyuan-mailbox-2.0.0-macos-universal.tar.gz | 308 KB | `3e42be09c8a253a042702c12a4642b2bc0a933294e7b62db02696e3f47002f95` |
| xiyuan-mailbox-2.0.0-windows-x64.tar.gz | 308 KB | `3e42be09c8a253a042702c12a4642b2bc0a933294e7b62db02696e3f47002f95` |
