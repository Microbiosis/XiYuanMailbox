# XiYuan Mailbox 更新日志

---

## v3.1.0 "Ocean" (2026-05-01)

**代号**: Ocean  
**发布日期**: 2026-05-01  
**主题**: 扩展性与用户体验提升

### 主要更新

#### 新功能

1. **插件系统** (Phase 1)
   - XiYuanPlugin - 插件基类
   - XiYuanPluginSandbox - 安全沙箱隔离
   - XiYuanPluginManager - 插件生命周期管理
   - 支持 filter/auth/storage/ui/protocol 五种插件类型
   - 热插拔支持

2. **主题编辑器** (Phase 2)
   - XiYuanTheme - 主题数据模型
   - XiYuanThemeEditor - 可视化主题编辑
   - TOML 格式导入导出
   - 预设主题支持

3. **搜索增强** (Phase 3)
   - XiYuanSearchParser - 高级搜索语法解析器
   - XiYuanSearchIndex - 全文搜索索引
   - XiYuanSearchEngine - 搜索引擎
   - 支持 AND/OR/NOT/分组/日期范围等高级语法

4. **模板系统** (Phase 4)
   - XiYuanTemplate - 模板数据模型
   - XiYuanTemplateEngine - 模板渲染引擎
   - 变量、助手、条件、循环支持
   - 自定义分隔符

5. **拼写检查** (Phase 5)
   - XiYuanDictionary - 多语言词典
   - XiYuanSpellChecker - 拼写检查器
   - NORMAL/STRICT/RELAXED 三种检查模式
   - 缩写词、数字词、连字符词支持

6. **测试框架** (Phase 6)
   - XiYuanTest - Lua 5.5 原生测试框架
   - 421+ 单元测试，100% 通过率
   - 支持套件、测试用例、断言
   - Mock 框架支持

7. **插件市场** (Phase 7)
   - XiYuanPluginMarket - 插件市场核心
   - XiYuanPluginStore - 商店 UI 和操作
   - XiYuanPluginRegistry - 本地插件注册表
   - 离线/本地插件管理支持

8. **跨平台支持** (Phase 9)
   - XiYuanPlatform - 跨平台抽象层
   - XiYuanPlatformLinux - Linux 平台实现
   - XiYuanPlatformWindows - Windows 平台实现
   - XiYuanPlatformMacOS - macOS 平台实现
   - 统一的系统路径、文件操作、进程管理

9. **API 接口与协议** (Phase 10)
   - XiYuanIMAP - IMAP4rev1 协议客户端
   - XiYuanSMTP - SMTP 协议客户端
   - XiYuanPOP3 - POP3 协议客户端
   - XiYuanOAuth - OAuth 2.0 认证模块
   - XiYuanNetClient - 通用网络客户端

10. **高级安全功能** (Phase 11)
   - XiYuanE2EE - 端到端加密支持
   - XiYuanPGP - PGP/GPG 集成
   - XiYuanKeyManager - 密钥管理器
   - 密钥生成、存储、轮换和撤销

### 测试统计

| 模块 | 测试数 |
|------|--------|
| 核心模块 | 126 |
| 扩展模块 | 295 |
| UI 组件 | 127+ |
| 插件市场 | 33 |
| 跨平台 | 30+ |
| 协议 | 30+ |
| 安全 | 30+ |
| **总计** | **540+** |

### 文件统计

- 源码文件: 89 个
- 测试文件: 17 个
- 文档文件: 8 个

---

## v3.0.0

**汐源邮箱 - 潮汐之源，连接无限**

发布日期: 2026年4月

---

## 关于 XiYuan Mailbox

XiYuan Mailbox (汐源邮箱) 是一个现代化、功能完整的邮件客户端系统，采用 Lua 5.5 技术栈构建，提供跨平台原生支持。

### 核心特性

- **模块化架构**: 7 层架构设计，职责清晰，便于维护和扩展
- **协议支持**: IMAP4rev1、SMTP、POP3 完整实现
- **安全加密**: OpenPGP 端到端加密、TLS/SSL 传输加密
- **本地存储**: SQLite 数据库、Maildir 格式支持
- **全文搜索**: FTS5 全文索引引擎
- **多端界面**: 原生 GUI、终端 TUI、命令行 CLI

---

## v3.0.0 主要更新

### 新功能

1. **全新架构**
   - 7 层模块化架构 (核心、协议、存储、加密、服务、UI、C 扩展)
   - XiYuan 命名规范统一
   - 无路径冗余、文件名冗余

2. **协议层增强**
   - IMAP4rev1 完整实现 (IDLE、SEARCH、FETCH 等)
   - SMTP 认证支持 (PLAIN、LOGIN、CRAM-MD5、XOAUTH2)
   - POP3 支持
   - MIME 完整解析和构建

3. **存储层优化**
   - SQLite 数据库抽象层
   - FTS5 全文搜索索引
   - LRU/LFU/FIFO/TTL 缓存系统
   - Maildir/Maildir++ 格式支持

4. **加密层**
   - OpenPGP 实现 (加密、解密、签名、验证)
   - 端到端加密会话管理
   - 密钥生成、导入、导出
   - Base64/32/16 编解码

5. **服务层**
   - 账户管理 (多账户支持)
   - 邮件同步 (增量/全量/Delta 同步)
   - 邮件搜索 (高级搜索、搜索建议)
   - 邮件过滤 (规则引擎)
   - 线程视图
   - 联系人管理 (vCard 导入导出)

6. **UI 层**
   - 原生桌面 GUI (GTK/Qt/Cocoa/Win32)
   - 终端 TUI (颜色、边框、按键处理)
   - 主题系统 (月光/海洋主题)
   - 邮件编辑器
   - 通知系统

7. **C 扩展**
   - xiyuan_json (JSON 解析)
   - xiyuan_socket (Socket 封装)
   - xiyuan_hash (哈希算法)
   - xiyuan_tls (TLS/SSL)

### 性能改进

- 核心模块性能优化
- 缓存策略完善
- 懒加载机制

### 修复问题

- 从 V1/V2 版本继承的问题已全部解决
- 新架构避免路径冗余和文件名冗余
- 目录嵌套限制在 3 层以内

---

## 系统要求

### 运行时

- **Lua**: 5.4+ (推荐 5.5)
- **LuaJIT**: 2.1+ (可选，性能优化)

### 可选依赖

- **OpenSSL**: TLS/SSL 加密支持
- **SQLite3**: 本地数据库
- **LuaSocket**: 网络通信
- **LuaSec**: SSL/TLS
- **jansson**: JSON 解析 (C 扩展)

### 支持平台

- Linux (GTK/Qt)
- macOS (Cocoa)
- Windows (Win32)

---

## 安装

### 从源码编译

```bash
# 克隆仓库
git clone 待发布
cd xiyuan-mailbox

# 构建 C 扩展 (可选)
make -C ext

# 运行
lua src/xiyan/init.lua
```

### 运行测试

```bash
# 单元测试
lua tests/run.lua

# 性能测试
lua benchmarks/benchmark.lua

# 兼容性测试
lua tests/compat.lua
```

---

## 项目结构

```
XiYuanMailbox/
├── src/                 # 源代码
│   └── xiyan/          # XiYuan 命名空间
│       ├── core/       # 核心模块
│       ├── protocol/   # 协议层
│       ├── storage/    # 存储层
│       ├── crypto/     # 加密层
│       ├── service/    # 服务层
│       └── ui/         # UI 层
├── ext/                 # C 扩展
├── config/              # 配置文件
├── tests/               # 测试
├── benchmarks/          # 性能测试
└── docs/                # 文档
```

---

## 迁移指南

### 从 v2 迁移

v3 采用全新的架构和命名规范，不兼容 v2 的直接迁移。

**主要变化:**

1. 模块路径从 `v2.*` 改为 `xiyan.*`
2. 类名统一添加 `XiYuan` 前缀
3. 配置文件格式更新
4. 数据库结构变更

**建议:**

1. 备份 v2 数据
2. 导出联系人 (vCard)
3. 全新安装 v3
4. 导入联系人

---

## 文档

- [项目方案](docs/XiYuanPlan_v3.0.md)
- [开发进度](docs/XiYuanProgress_v3.0.md)
- [协议设计](docs/PROTOCOL_DESIGN.md)
- [旧版本分析](docs/V1_V2_DETAILED_ANALYSIS.md)
- [功能对比](docs/V2_V3_FEATURE_COMPARISON.md)
- [代理规范](AGENTS.md)

---

## 许可证

XiYuan Mailbox 采用 MIT 许可证。详见 [LICENSE](LICENSE) 文件。

---

## 致谢

- Lua 社区
- OpenSSL 项目
- jansson 项目
- 所有开源贡献者

---

## 联系

- 问题反馈: GitHub Issues
- 邮箱: support@xiyuan.com

---

*汐源邮箱 - 潮汐之源，连接无限*
