# 汐源邮箱 2.0.0-beta.1 发布说明

## 版本信息

- **版本**: 2.0.0-beta.1
- **发布日期**: 2026-04-29
- **许可证**: MIT

## 简介

汐源邮箱 - 安全可靠的电子邮件客户端 是一款基于 Lua 5.5 的现代电子邮件客户端，具有以下特点：

- 跨平台支持 (Linux / macOS / Windows)
- 简洁高效的终端界面 (TUI)
- 功能完整的桌面界面 (Desktop)
- 安全可靠的邮件同步
- 支持 IMAP / SMTP / POP3 协议
- OAuth 认证支持
- 本地邮件缓存
- 强大的搜索功能
- 隐私保护（追踪器阻止、钓鱼检测）

## 系统要求

| 组件 | 要求 |
|------|------|
| Lua | 5.4+ 或 LuaJIT |
| OpenSSL | 1.1.0+ |
| 内存 | 最低 512MB，推荐 2GB+ |
| 磁盘 | 500MB 可用空间 |

## 安装说明

### Linux / macOS

```bash
# 解压安装包
tar -xzf xiyuan-mailbox-2.0.0-beta.1-linux-x64.tar.gz

# 运行安装脚本
./install.sh

# 或者手动安装
sudo cp -r src/* /usr/local/lib/xiyuan/
sudo ln -s /usr/local/lib/xiyuan/init.lua /usr/local/bin/xiyuan
```

### Windows

```powershell
# 使用 Git Bash 或 WSL
tar -xzf xiyuan-mailbox-2.0.0-beta.1-windows-x64.tar.gz
./install.sh
```

## 主要更新

### 核心引擎层
- 配置管理（TOML/JSON/YAML）
- 多级别日志系统
- 事件总线（发布订阅）
- 统一错误处理
- 线程池支持
- MIME 类型处理
- 加密工具（MD5/SHA/HMAC）
- URL 编解码

### 协议服务层
- IMAP4rev1 完整实现
- SMTP 发送支持
- POP3 支持
- OAuth 2.0 认证

### 数据存储层
- Maildir 本地存储
- LRU 缓存
- 全文索引
- SQLite 数据库

### 界面层
- 终端界面（TUI）
- 桌面界面（GTK/Qt 风格）
- 深色/浅色主题
- Proton Mail 风格

### C/C++ 扩展
- Socket 网络库
- JSON 解析器
- POSIX 正则表达式
- 文件系统操作
- TLS 加密

## 已知问题

- 性能基准测试中 bit32 模块依赖（需安装 LuaBitOp）
- 部分 OAuth 提供商可能需要额外的配置

## 下载文件

| 文件名 | 平台 | 说明 |
|--------|------|------|
| xiyuan-mailbox-2.0.0-beta.1-linux-x64.tar.gz | - | 0.6 KB |
| xiyuan-mailbox-2.0.0-beta.1-macos-universal.tar.gz | - | 0.6 KB |
| xiyuan-mailbox-2.0.0-beta.1-windows-x64.tar.gz | - | 0.6 KB |

## 联系我们

- 官方网站: https://xiyuan.io
- 问题反馈: https://github.com/xiyuan/xiyuan-mailbox/issues
- 社区论坛: https://community.xiyuan.io

---

*此版本为 Beta 测试版，可能存在不稳定情况。欢迎提交问题反馈！*
