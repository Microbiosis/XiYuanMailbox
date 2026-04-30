# XiYuan Mailbox v2.0 - Agent 开发规范

## 项目概述

汐源邮箱（XiYuan Mailbox）是一个使用 Lua 5.5 开发的现代、安全、跨平台邮件客户端。

### 核心目标

- 原生 GUI + TUI 双界面支持
- IMAP / SMTP / POP3 协议实现
- OAuth 2.0 认证支持
- 端到端加密
- 本地数据存储

### 技术栈

- **主语言**: Lua 5.5
- **扩展语言**: C/C++ (用于性能关键模块)
- **UI**: TUI (LPeg/CDK) + 原生桌面 GUI
- **协议**: IMAP4rev1, SMTP, POP3
- **认证**: OAuth 2.0, SASL

## 目录结构

```
/workspace/projects/
├── src/                    # 源代码
│   ├── xiyuan/           # 核心引擎层 (xiyuan_*)
│   ├── protocol/         # 协议服务层 (xiyuan_imap/smtp/pop3/oauth)
│   ├── service/          # 业务逻辑层 (sync/search/contact)
│   ├── storage/         # 数据存储层 (maildir/cache/index/db)
│   ├── tui/              # 界面展现层 - 终端界面
│   │   ├── init.lua
│   │   ├── xiyuan_tui/   # TUI 核心模块
│   │   ├── desktop/      # 桌面界面模块
│   │   │   └── xiyuan_desktop/
│   │   │       ├── xiyuan_mail_window.lua  # 邮件主窗口
│   │   │       ├── xiyuan_mail_app.lua      # 邮件桌面应用
│   │   │       ├── xiyuan_compose_dialog.lua # 写邮件对话框
│   │   │       └── event_bus.lua           # 事件总线
│   │   └── themes/       # TUI 主题
│   └── ui/               # 界面展现层 - GUI 组件
│       ├── init.lua
│       ├── xiyuan_widget/ # Widget 组件库
│       │   ├── maillist.lua   # 邮件列表组件
│       │   ├── mailview.lua   # 邮件阅读器组件
│       │   └── folderlist.lua # 文件夹列表组件
│       └── xiyuan_markdown/ # Markdown 编辑器
├── ext/                   # C/C++ 扩展
│   ├── include/          # 头文件
│   └── src/              # C 源码
├── config/               # 配置文件
│   ├── xiyuan.toml      # 主配置
│   ├── account.example.toml
│   ├── theme/
│   └── shortcuts.lua
├── scripts/              # 构建脚本
│   ├── build_ext.sh     # C 扩展编译
│   ├── setup.sh         # 安装脚本
│   ├── test.sh          # 测试脚本
│   └── package.sh       # 打包脚本
├── docs/                 # 文档
├── tests/                # 测试
│   ├── unit/           # 单元测试
│   ├── integration/    # 集成测试
│   └── benchmark/      # 性能测试
└── v2_plan.md          # 开发方案

## 命名规范

### 文件命名

- 所有 Lua 模块使用 `xiyuan_` 前缀
- 示例: `xiyuan_config/loader.lua`, `xiyuan_imap/client.lua`

### 类命名

- 使用 PascalCase
- 示例: `XiyuanLogger`, `XiyuanIMAPClient`

### 方法命名

- 使用 snake_case
- 示例: `load_config()`, `connect_server()`

### 常量命名

- 使用全大写 + 下划线
- 示例: `MAX_RETRY_COUNT`, `DEFAULT_TIMEOUT`

## 模块依赖

### 核心依赖链

```
init.lua
  └── xiyuan/
        ├── xiyuan_config/      # 配置加载
        ├── xiyuan_log/         # 日志系统
        ├── xiyuan_error/       # 错误处理
        ├── xiyuan_event/       # 事件总线
        └── xiyuan_crypto/      # 加密模块
```

### 协议依赖

```
XiyuanMailbox
  ├── XiyuanIMAP
  │     └── XiyuanConfig, XiyuanLog
  ├── XiyuanSMTP
  │     └── XiyuanConfig, XiyuanLog
  └── XiyuanOAuth2
        └── XiyuanCrypto
```

### E2EE 依赖

```
XiyuanE2EE
  ├── xiyuan_e2ee.key         # 密钥生成与管理
  ├── xiyuan_e2ee.keyring     # 密钥环管理
  ├── xiyuan_e2ee.signature   # 数字签名
  ├── xiyuan_e2ee.encrypt     # 加密与解密
  ├── xiyuan_e2ee.keyserver   # 密钥服务器
  ├── xiyuan_e2ee.packet      # OpenPGP 数据包
  ├── xiyuan_e2ee.armor       # ASCII Armor 编解码
  └── xiyuan_crypto.base64   # Base64 编解码
```

## 常见模式

### 模块导出

```lua
-- init.lua
local M = {}

-- 子模块
M.Config = require("xiyuan_config")
M.Log = require("xiyuan_log")

return M
```

### 类定义

```lua
local ClassName = {}
ClassName.__index = ClassName

function ClassName.new(options)
    local self = setmetatable({}, ClassName)
    self.options = options or {}
    return self
end

return ClassName
```

### 错误处理

```lua
local function safe_call(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then
        return false, result  -- error
    end
    return true, result       -- success
end
```

## 构建与运行

### 编译 C 扩展

```bash
./scripts/build_ext.sh
```

### 运行测试

```bash
./scripts/test.sh --unit
```

### 启动应用

```bash
lua src/init.lua
```

## 已知约束

- Lua 5.5 为目标版本，不使用 LuaJIT 特有功能
- 跨平台支持需要处理路径分隔符
- C 扩展需要在构建时编译
- E2EE 模块中 `xiyuan_utils/string.lua` 的 `repeat` 函数已重命名为 `rep`（避免 Lua 保留关键字）

## E2EE 模块

### 模块结构

```
src/xiyuan/xiyuan_e2ee/
├── init.lua         # 模块入口
├── key.lua          # 密钥生成与管理
├── keyring.lua      # 密钥环管理
├── signature.lua    # 数字签名与验证
├── encrypt.lua      # 加密与解密
├── keyserver.lua    # HKP/WKD 密钥服务器
├── packet.lua       # OpenPGP 数据包
└── armor.lua        # ASCII Armor 编解码
```

### 关键类

- `KeyPair`: RSA/ECC 密钥对
- `SecretKey`: 私钥封装
- `PublicKey`: 公钥封装
- `SubKey`: 子密钥
- `UserID`: 用户标识
- `ArmorBlock`: Armor 块结构

### 算法支持

- **对称加密**: IDEA, TripleDES, CAST5, AES-128/192/256, Blowfish, Twofish, Camellia-128/192/256
- **公钥算法**: RSA, RSA-E, RSA-S, ElGamal, DSA, ECDH, ECDSA, EdDSA
- **哈希算法**: MD5, SHA-1, RIPE-MD160, SHA2-224/256/384/512, SHA3-224/256/384/512, BLAKE2b-160/256/512

## 用户偏好

- 用户使用中文界面优先
- 配置文件使用 TOML 格式
- 日志级别默认 INFO
