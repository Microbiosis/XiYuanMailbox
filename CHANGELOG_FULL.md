# 汐源邮箱 XiYuan Mailbox 完整变更日志

> *「汐之渊深，源之流长」—— 记录汐源邮箱从 V1 到 V2 的每一次进化*

---

## 版本历史

| 版本 | 状态 | 说明 |
|------|------|------|
| [1.0.0](#v100---2023) | 正式版 | 初始版本，基础邮件功能 |
| [2.0.0](#v200---开发中) | 开发中 | 全新架构，全平台支持 |
| [2.0.1-alpha](#v201-alpha---2024) | Alpha | C 扩展实现，测试框架完成 |
| [2.0.1-beta](#v201-beta---2024) | Beta | 目录结构重组，核心模块初版 |
| [2.0.2](#v202---2024) | 开发中 | 协议实现、数据库、TUI 界面 |

---

## [V2.0.2] - 2024

> **开发中** - 协议层、存储层、界面层全面完善

### 新增

#### Phase 34: C 扩展完善与测试

#### Phase 34: C 扩展完善与测试

| 编号 | 文件 | 说明 |
|------|------|------|
| 1 | `ext/src/tls.lua` | TLS/Lua 绑定 |
| 2 | `ext/src/socket.lua` | Socket/Lua 绑定 |
| 3 | `ext/src/json.lua` | JSON/Lua 绑定 |
| 4 | `tests/unit/test_ext_module.lua` | 单元测试 |
| 5 | `tests/integration/test_ext_integration.lua` | 集成测试 |

**TLS 模块完善**：
- Lua 绑定层封装
- TLS 1.2/TLS 1.3 支持
- 证书验证模式
- SNI 设置
- HTTPS 请求便捷函数

**Socket 模块完善**：
- Lua 绑定层封装
- TCP/UDP Socket
- 阻塞/非阻塞模式
- IP 地址转换

**JSON 模块完善**：
- Lua 完整实现
- JSON 解析器
- JSON 编码器
- 格式化输出

**测试结果**：58/58 全部通过

#### Phase 33: TUI 界面适配

| 编号 | 文件 | 说明 |
|------|------|------|
| 1 | `src/tui/xiyuan_tui/component/maillist.lua` | 终端邮件列表 |
| 2 | `src/tui/xiyuan_tui/component/mailview.lua` | 终端邮件阅读器 |
| 3 | `src/tui/xiyuan_tui/component/folderlist.lua` | 终端文件夹列表 |
| 4 | `src/tui/xiyuan_tui/theme/init.lua` | 主题管理器 |

**TUI 邮件列表功能**：
- 邮件状态图标（未读 +/星标 */已读）
- 发件人、主题、预览、时间显示
- 6 种排序方式（按日期/发件人/主题）
- 文本截断和时间格式化

**TUI 邮件阅读器功能**：
- 邮件头部显示（发件人、收件人、时间、主题）
- 正文文本自动换行
- 附件指示器
- 滚动操作支持

**TUI 文件夹列表功能**：
- 特殊文件夹图标（收件箱📥/草稿箱📝/已发送📤等）
- 中文文件夹名称
- 文件夹树结构
- 展开/折叠和计数显示

**主题系统**：
- 深色主题
- 浅色主题
- 高对比度主题
- Solarized 主题
- Nord 主题
- ANSI 转义序列生成

#### Phase 32: 数据库持久化存储

| 编号 | 文件 | 说明 |
|------|------|------|
| 1 | `src/storage/xiyuan_db/mail.lua` | 邮件 DAO |
| 2 | `src/storage/xiyuan_db/folder.lua` | 文件夹 DAO |
| 3 | `src/storage/xiyuan_db/attachment.lua` | 附件 DAO |

**邮件数据库功能**：
- 邮件 CRUD 操作
- 邮件搜索、分页、批量操作
- 线程管理、星标、未读状态

**文件夹数据库功能**：
- 文件夹 CRUD 操作
- 特殊文件夹（INBOX/草稿/已发送/垃圾箱等）
- 文件夹同步和订阅管理

**附件数据库功能**：
- 附件元数据管理
- 下载状态追踪
- 按类型统计

**数据库表结构**：
- `folders` 表 - 文件夹信息
- `mails` 表 - 邮件信息
- `attachments` 表 - 附件信息
- 完整索引设计

#### Phase 31: IMAP/SMTP 协议实现

| 编号 | 文件 | 说明 |
|------|------|------|
| 1 | `src/protocol/xiyuan_imap/parser.lua` | IMAP 响应解析 |
| 2 | `src/protocol/xiyuan_imap/init.lua` | IMAP 常量定义 |
| 3 | `src/protocol/xiyuan_imap/client.lua` | IMAP 客户端 |
| 4 | `src/protocol/xiyuan_imap/command.lua` | IMAP 命令 |
| 5 | `src/protocol/xiyuan_smtp/init.lua` | SMTP 常量定义 |
| 6 | `src/protocol/xiyuan_smtp/client.lua` | SMTP 客户端 |
| 7 | `src/protocol/connection/manager.lua` | 连接管理器 |

**IMAP 模块完善**：
- 修复 LIST 响应解析语法错误
- 添加 SPEC 常量（IMAP4rev1）
- 添加 FLAGS 常量
- 添加 host/port/ssl 快捷属性
- 添加 _new_command() 和 _normalize_folder() 方法

**SMTP 模块完善**：
- 添加 RESPONSE 常量
- 添加 AUTH 常量
- 添加快捷属性和方法

**连接管理器功能**：
- IMAP/SMTP 连接池管理
- 连接状态管理
- 自动重连
- 空闲连接清理

**核心模块补充**：
- `xiyuan_cache` - 缓存模块
- `xiyuan_validator` - 验证器模块
- `xiyuan_logger` - 日志模块
- `xiyuan_event` - 事件总线 new() 方法

### 修复

| 文件 | 问题 | 修复 |
|------|------|------|
| `xiyuan_error/codes.lua` | PROT_BAD_SEQUENCE 大小写错误 | 修复为 PROT_BAD_SEQUENCE |
| `xiyuan_config/validator.lua` | schema.if 保留字访问 | 改为 schema["if"] |
| `xiyuan_config/merger.lua` | 语法错误（第190行 } 应为 end） | 语法修复 |
| `xiyuan_imap/parser.lua` | LIST 正则模式语法错误 | 重写正则模式 |

### 测试

| 测试文件 | 用例数 | 状态 |
|----------|--------|------|
| `tests/unit/test_tui.lua` | 29 | ✅ 通过 |
| `tests/unit/test_database.lua` | 19 | ✅ 通过 |
| `tests/unit/test_protocol.lua` | 24 | ✅ 通过 |

**本版本测试结果**：72/72 全部通过

---

## [V2.0.1-beta] - 2024

> **Beta 测试版** - 目录结构重组，核心模块初版完成

### 新增

#### 目录结构重组
- 严格遵循 v2_plan.md 规范
- 目录结构位置规范化

#### TUI 模块
| 编号 | 文件 | 说明 |
|------|------|------|
| 1 | `src/tui/init.lua` | TUI 模块入口 |
| 2 | `src/tui/xiyuan_tui/` | TUI 核心模块 |
| 3 | `src/tui/desktop/` | Desktop 桌面模块 |
| 4 | `src/tui/themes/` | TUI 主题系统 |

#### UI 组件库
| 编号 | 文件 | 说明 |
|------|------|------|
| 1 | `src/ui/xiyuan_widget/` | Widget 组件库 |
| 2 | `src/ui/xiyuan_markdown/` | Markdown 解析器 |

### 修复

| 原路径 | 新路径 | 说明 |
|--------|--------|------|
| `src/ui/tui/` | `src/tui/xiyuan_tui/` | TUI 路径修正 |
| `src/desktop/` | `src/tui/desktop/` | Desktop 路径修正 |

---

## [V2.0.1-alpha] - 2024

> **Alpha 预览版** - C 扩展编译成功，测试框架完成

### 新增

#### C 扩展实现

| 编号 | 模块 | 说明 |
|------|------|------|
| 1 | `xiyuan_socket.so` | 网络 Socket |
| 2 | `xiyuan_tls.so` | TLS/SSL 加密 |
| 3 | `xiyuan_json.so` | JSON 编解码 |
| 4 | `xiyuan_regex.so` | 正则表达式 |
| 5 | `xiyuan_thread.so` | 多线程 |
| 6 | `xiyuan_dns.so` | DNS 解析 |
| 7 | `xiyuan_fs.so` | 文件系统 |

#### 测试框架

| 编号 | 文件 | 用例数 |
|------|------|--------|
| 1 | `tests/unit/test_*.lua` | 14 |
| 2 | `ext/test_*.lua` | 11 |
| 3 | `tests/integration/` | 8 |

### 修复

- C 扩展编译问题（Windows API 兼容）
- 平台检测机制

### 构建

- 7 个 C 扩展模块成功编译

---

## [V2.0.0] - 开发中

> **开发中** - 全新架构，全平台支持

### 新增

#### 核心引擎
| 模块 | 说明 |
|------|------|
| `xiyuan_config` | 配置管理系统 |
| `xiyuan_log` | 日志系统 |
| `xiyuan_error` | 错误处理 |
| `xiyuan_event` | 事件总线 |
| `xiyuan_crypto` | 密码学模块 |

**密码学模块功能**：
- AES 加密
- RSA 加密
- HMAC 消息认证
- 哈希函数 (MD5, SHA1, SHA256)
- 安全随机数生成
- Base64 编解码

#### 协议实现
| 模块 | 说明 |
|------|------|
| IMAP4rev1 客户端 | 文件夹管理、消息操作、搜索、IDLE 推送 |
| SMTP 客户端 | 邮件发送、认证机制 |
| POP3 客户端 | 邮件接收 |
| OAuth 2.0 | Google/Microsoft 认证 |

**SMTP 认证机制**：
- PLAIN
- LOGIN
- CRAM-MD5
- XOAUTH2

#### 服务层
| 模块 | 说明 |
|------|------|
| `xiyuan_sync` | 同步服务 |
| `xiyuan_search` | 搜索引擎 |
| `xiyuan_contact` | 联系人服务 |
| `xiyuan_account` | 账户管理 |
| `xiyuan_attachment` | 附件处理 |
| `xiyuan_mailbox` | 邮箱服务 |
| `xiyuan_signature` | 签名管理 |
| `xiyuan_security` | 安全策略 |

#### 用户界面 - Desktop GUI
| 组件 | 说明 |
|------|------|
| Application | 应用框架 |
| Window | 窗口管理 |
| Layout | 布局系统 |
| Menu | 菜单系统 |
| Toolbar | 工具栏 |
| Shortcut | 快捷键 |
| Theme | 主题系统 |
| Storage | 存储管理 |
| EventBus | 事件总线 |

#### 用户界面 - TUI
| 组件 | 说明 |
|------|------|
| Screen | 屏幕管理 |
| Widget | 组件系统 |
| Layout | 布局管理 |
| Input | 输入处理 |
| Draw | 绘图函数 |
| Color | 颜色管理 |
| Box | 布局盒子 |
| Window | 窗口系统 |
| Hook | 钩子系统 |
| Style | 样式系统 |
| TextBox | 文本框 |
| Theme | 主题 |

#### 用户界面 - Widget 组件库
| 组件 | 说明 |
|------|------|
| Button | 按钮 |
| Label | 标签 |
| Input | 输入框 |
| List | 列表 |
| Tree | 树形控件 |
| Dialog | 对话框 |
| Menu/MenuBar | 菜单/菜单栏 |
| CheckBox | 复选框 |
| ComboBox | 下拉框 |
| Panel | 面板 |
| TabControl | 选项卡 |
| Splitter | 分割器 |
| ProgressBar | 进度条 |
| ToolTip | 工具提示 |
| ScrollView | 滚动视图 |
| BoxLayout/GridLayout | 布局 |

#### 数据存储
| 模块 | 说明 |
|------|------|
| `xiyuan_maildir` | Maildir 格式存储 |
| `xiyuan_cache` | 缓存管理 |
| `xiyuan_index` | 搜索索引 |
| `xiyuan_db` | 数据库存储 |

#### 构建系统
| 工具 | 说明 |
|------|------|
| CMake | 构建配置 |
| Makefile | 自动构建 |
| Python | 打包工具 |
| Shell | 脚本工具 |

#### 配置文件
| 文件 | 说明 |
|------|------|
| `xiyuan.toml` | 主配置 |
| `account.example.toml` | 账户配置示例 |
| `theme.toml` | 主题配置 |
| `shortcuts.lua` | 快捷键配置 |

---

## [V1.0.0] - 2023

> **正式版** - 初始版本，基础邮件功能

### 新增

#### 基础功能
- 邮件接收（IMAP）
- 邮件发送（SMTP）
- 账户管理
- 联系人管理
- 邮件搜索

#### 用户界面
- 桌面 GUI 界面
- 邮件列表视图
- 邮件阅读视图
- 写邮件编辑器
- 文件夹导航

#### 数据存储
- 本地邮件缓存
- 配置持久化
- 联系人存储

### 技术特点
- Lua 5.5 开发
- 原生桌面应用
- 单一平台支持

### 已知限制
- 仅支持单一平台
- 无 TUI 界面
- 无端到端加密
- 无离线支持

---

## V1 到 V2 重大变化

### 架构升级

| 方面 | V1.0.0 | V2.0.0 |
|------|---------|---------|
| 语言 | Lua 5.5 | Lua 5.5 + C 扩展 |
| 平台 | 单一平台 | 全平台支持 |
| 界面 | 仅 GUI | GUI + TUI 双界面 |
| 存储 | 简单缓存 | Maildir + 数据库 |
| 加密 | 无 | E2EE 端到端加密 |
| 测试 | 无 | 完整测试框架 |

### 新增功能

1. **TUI 终端界面**
   - 纯终端操作
   - 无需图形环境
   - 主题支持

2. **E2EE 端到端加密**
   - OpenPGP 标准
   - 密钥环管理
   - 数字签名

3. **C 扩展优化**
   - 性能关键模块 C 实现
   - Socket/TLS/JSON/Regex
   - 多线程支持

4. **完整测试覆盖**
   - 单元测试
   - 集成测试
   - 性能测试

5. **协议增强**
   - OAuth 2.0 认证
   - IDLE 推送支持
   - 连接池管理

### 目录结构变化

```
V1:
├── src/
│   ├── main.lua
│   ├── ui/
│   └── protocol/

V2:
├── src/
│   ├── xiyuan/          # 核心引擎
│   ├── protocol/        # 协议层
│   ├── service/         # 服务层
│   ├── storage/         # 存储层
│   ├── tui/             # 终端界面
│   └── ui/              # 图形界面
├── ext/                 # C 扩展
├── tests/               # 测试
└── config/              # 配置
```

---

## 统计信息

### 累计测试用例

| 版本/阶段 | 测试用例数 | 状态 |
|-----------|------------|------|
| V2.0.2 - Phase 34 | 58 | ✅ |
| V2.0.2 - Phase 33 | 29 | ✅ |
| V2.0.2 - Phase 32 | 19 | ✅ |
| V2.0.2 - Phase 31 | 24 | ✅ |
| V2.0.2 - Phase 30 | 73 | ✅ |
| V2.0.1-alpha | 33 | ✅ |
| **总计** | **236** | ✅ **全部通过** |

### 新增文件统计

| 类别 | 文件数 |
|------|--------|
| 核心引擎 | 15+ |
| 协议实现 | 10+ |
| 服务层 | 8+ |
| 存储层 | 10+ |
| TUI 组件 | 15+ |
| GUI 组件 | 20+ |
| C 扩展 | 7 |
| 测试用例 | 50+ |
| **总计** | **130+** |

---

## 致谢

> 汐源邮箱的每一次进步都离不开社区的支持。

- Lua 社区
- OpenPGP 标准
- 所有贡献者

---

*最后更新：2024 年*
