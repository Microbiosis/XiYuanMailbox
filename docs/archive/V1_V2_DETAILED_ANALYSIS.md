# XiYuan Mailbox V1/V2 详细分析报告

> **已归档**（2026-12-12）：记录 V1/V2 旧版源码的详细分析，其统计与结论只对旧版本成立。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)

> 生成时间: 2026年5月
>
> 目的: 提取可复用的功能，列出问题清单，避免重蹈覆辙

---

## 一、V1 版本分析 (v1_legacy)

### 1.1 文件统计

| 类型 | 数量 |
|------|------|
| Lua 模块 | 115 个 |
| 配置文件 | 12 个 |
| 文档 | 5 个 |

### 1.2 目录结构

```
v1_legacy/
├── xiyuan/                    # 主模块 (小写命名问题)
│   ├── core/                 # 核心功能
│   │   ├── error/
│   │   ├── config/
│   │   ├── logger/
│   │   └── event/
│   ├── protocol/             # 协议
│   │   ├── imap/
│   │   ├── smtp/
│   │   └── pop3/
│   ├── service/             # 业务服务
│   ├── storage/            # 存储
│   ├── ui/                 # UI (TUI + GUI)
│   └── lib/                # 库 (命名混乱)
├── lua-5.5.0/              # Lua 运行时
└── docs/
```

### 1.3 V1 可复用功能清单

| 模块 | 文件 | 可复用性 | 说明 |
|------|------|----------|------|
| 错误处理 | `core/error/` | ⭐⭐⭐ 高 | 错误类型定义可参考 |
| 日志系统 | `core/logger/` | ⭐⭐ 中 | 日志格式、级别定义 |
| 字符串工具 | `lib/utils/str.lua` | ⭐⭐⭐ 高 | 完整的字符串操作 |
| 路径工具 | `lib/utils/path.lua` | ⭐⭐⭐ 高 | 跨平台路径处理 |
| 时间工具 | `lib/utils/time.lua` | ⭐⭐⭐ 高 | 时间格式化 |
| 表格工具 | `lib/utils/table.lua` | ⭐⭐⭐ 高 | 表格合并、深拷贝 |
| MIME 基础 | `protocol/mime/` | ⭐⭐ 中 | 基础 MIME 解析 |
| IMAP 基础 | `protocol/imap/` | ⭐ 中 | 基础连接逻辑 |

### 1.4 V1 问题清单

| ID | 问题 | 严重性 | 教训 |
|----|------|--------|------|
| V1-01 | `xiyuan/` 小写目录，代码用 `XiYuan` | 高 | 命名必须统一大小写 |
| V1-02 | `lib/` 与 `core/` 边界不清 | 中 | 按职责分层，不混用 |
| V1-03 | `logger/logger_config.lua` 冗余命名 | 低 | 文件名不应重复目录名 |
| V1-04 | UI 模块分散在多处 | 中 | 同一功能集中管理 |
| V1-05 | 缺少模块索引 | 低 | 需要统一的 require 入口 |

---

## 二、V2 版本分析 (v2_legacy)

### 2.1 文件统计

| 类型 | 数量 |
|------|------|
| Lua 模块 | 300+ 个 |
| C 扩展 | 4 个 |
| 配置文件 | 20+ 个 |
| 测试文件 | 30+ 个 |

### 2.2 V2 可复用功能清单

#### 协议层 (⭐⭐⭐ 高度可复用)

| 模块 | 文件路径 | 功能 | 可复用性 |
|------|---------|------|----------|
| **IMAP 客户端** | `src/protocol/xiyuan_imap/client.lua` | 完整 IMAP4rev1 实现 | ⭐⭐⭐ |
| | | - 状态机管理 | | |
| | | - 邮箱选择/文件夹操作 | | |
| | | - 邮件获取/标志管理 | | |
| | | - IDLE 推送支持 | | |
| **IMAP 搜索** | `src/protocol/xiyuan_imap/search.lua` | IMAP 搜索命令 | ⭐⭐⭐ |
| **SMTP 客户端** | `src/protocol/xiyuan_smtp/client.lua` | 完整 SMTP 实现 | ⭐⭐⭐ |
| | | - 认证 (PLAIN/LOGIN/CRAM-MD5) | | |
| | | - 邮件发送 | | |
| | | - 收件人验证 | | |
| **MIME 构建** | `src/protocol/xiyuan_smtp/mime.lua` | MIME 消息构建 | ⭐⭐⭐ |
| | | - 头部编码 | | |
| | | - 多部分消息 | | |
| | | - 附件处理 | | |
| **OAuth2** | `src/protocol/xiyuan_oauth/oauth2.lua` | OAuth 2.0 认证 | ⭐⭐⭐ |
| | | - Google/Outlook 支持 | | |
| | | - Token 管理 | | |
| | | - 刷新机制 | | |

#### 加密层 (⭐⭐⭐ 高度可复用)

| 模块 | 文件路径 | 功能 | 可复用性 |
|------|---------|------|----------|
| **E2EE 核心** | `src/xiyuan/xiyuan_e2ee/init.lua` | 端到端加密 | ⭐⭐⭐ |
| | | - PGP 签名/加密 | | |
| | | - 密钥管理 | | |
| **密钥生成** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/key.lua` | RSA/ECC 密钥 | ⭐⭐⭐ |
| **密钥环** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/keyring.lua` | 密钥存储 | ⭐⭐ |
| **签名** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/signature.lua` | 数字签名 | ⭐⭐⭐ |
| **加密** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/encrypt.lua` | 消息加密 | ⭐⭐⭐ |
| **PGP 数据包** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/packet.lua` | OpenPGP 数据包 | ⭐⭐⭐ |
| **ASCII Armor** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/armor.lua` | PGP armor 编解码 | ⭐⭐⭐ |
| **密钥服务器** | `src/xiyuan/xiyuan_e2ee/xiyuan_e2ee/keyserver.lua` | HKP/WKD | ⭐⭐ |
| **Base64** | `src/xiyuan/xiyuan_crypto/base64.lua` | RFC 4648 | ⭐⭐⭐ |
| **TLS 封装** | `src/xiyuan/xiyuan_net/tls.lua` | TLS 连接 | ⭐⭐⭐ |

#### 存储层 (⭐⭐⭐ 高度可复用)

| 模块 | 文件路径 | 功能 | 可复用性 |
|------|---------|------|----------|
| **数据库** | `src/storage/xiyuan_db/db.lua` | SQLite 封装 | ⭐⭐⭐ |
| | | - 连接池 | | |
| | | - 事务支持 | | |
| | | - 多种驱动 | | |
| **邮件存储** | `src/storage/xiyuan_db/mail.lua` | 邮件 CRUD | ⭐⭐⭐ |
| **索引引擎** | `src/storage/xiyuan_index/` | 全文索引 | ⭐⭐⭐ |
| **缓存** | `src/storage/xiyuan_cache/` | 多级缓存 | ⭐⭐ |

#### 工具层 (⭐⭐⭐ 高度可复用)

| 模块 | 文件路径 | 功能 | 可复用性 |
|------|---------|------|----------|
| **Utils 主模块** | `src/xiyuan/xiyuan_utils/init.lua` | 工具统一入口 | ⭐⭐⭐ |
| **字符串工具** | `src/xiyuan/xiyuan_utils/string.lua` | 完整字符串操作 | ⭐⭐⭐ |
| | | - trim/split/repeat | | |
| | | - 大小写转换 | | |
| | | - Base64/Hex 编码 | | |
| | | - MIME 头部编码 | | |
| | | - URL 编码 | | |
| | | - HTML 转义 | | |
| **表格工具** | `src/xiyuan/xiyuan_utils/table.lua` | 表格操作 | ⭐⭐⭐ |
| **路径工具** | `src/xiyuan/xiyuan_utils/path.lua` | 跨平台路径 | ⭐⭐⭐ |
| **时间工具** | `src/xiyuan/xiyuan_utils/time.lua` | 时间处理 | ⭐⭐⭐ |
| **网络编码** | `src/xiyuan/xiyuan_net/encode.lua` | 各种编码 | ⭐⭐⭐ |

#### 服务层 (⭐⭐ 可复用)

| 模块 | 文件路径 | 功能 | 可复用性 |
|------|---------|------|----------|
| **账户服务** | `src/service/xiyuan_account/` | 账户管理 | ⭐⭐ |
| **邮件服务** | `src/service/xiyuan_mailbox/` | 邮件业务 | ⭐⭐ |
| **搜索服务** | `src/service/xiyuan_search/` | 全文搜索 | ⭐⭐ |
| **联系人** | `src/service/xiyuan_contact/` | 联系人管理 | ⭐⭐ |
| **同步服务** | `src/service/xiyuan_sync/` | 邮件同步 | ⭐⭐ |

#### UI 层 (⭐ 部分可复用)

| 模块 | 文件路径 | 功能 | 可复用性 |
|------|---------|------|----------|
| **桌面 UI** | `src/tui/desktop/xiyuan_desktop/` | 桌面界面 | ⭐ 框架参考 |
| **终端 UI** | `src/tui/xiyuan_tui/` | TUI 界面 | ⭐ 组件参考 |
| **邮件列表** | `src/ui/xiyuan_widget/maillist.lua` | 列表组件 | ⭐ 布局参考 |
| **邮件阅读** | `src/ui/xiyuan_widget/mailview.lua` | 阅读组件 | ⭐ 布局参考 |

### 2.3 V2 问题清单

#### 命名问题 (最严重)

| ID | 问题 | 代码示例 | 教训 |
|----|------|---------|------|
| V2-01 | **路径冗余** | `src/xiyuan/xiyuan_config/xiyuan_config/` | 禁止目录名+子目录名重复 |
| V2-02 | **文件名冗余** | `xiyuan_e2ee/xiyuan_e2ee/key.lua` | 禁止文件名重复目录名 |
| V2-03 | **子目录同名** | `tui/xiyuan_tui/` | 子目录不应与父目录同名 |
| V2-04 | **同义重复** | `xiyuan_log/` 和 `xiyuan_logger/` | 同功能只保留一个 |
| V2-05 | **层级命名不一** | `src/xiyuan/` 全小写 vs `src/storage/` 无前缀 | 同级必须风格一致 |

#### 结构问题

| ID | 问题 | 代码示例 | 教训 |
|----|------|---------|------|
| V2-06 | **嵌套过深** | `src/tui/desktop/xiyuan_desktop/xiyuan_desktop/component/` (5层) | 最多 3 层 |
| V2-07 | **模块重复** | `cache/` 在 `xiyuan/` 和 `storage/` 各有 | 功能模块唯一 |
| V2-08 | **UI 分散** | `src/tui/` 和 `src/ui/` 各有组件 | 统一管理 |
| V2-09 | **协议与服务边界** | IMAP 在 `protocol/` 和 `service/` 各有 | 职责清晰 |

#### 依赖问题

| ID | 问题 | 代码示例 | 教训 |
|----|------|---------|------|
| V2-10 | **循环依赖** | `require` 链形成环 | 禁止循环 |
| V2-11 | **硬编码路径** | `require("xiyuan.xiyuan_config")` | 使用相对路径 |
| V2-12 | **耦合紧密** | 模块间直接访问内部状态 | 使用 API |

---

## 三、V1/V2 共同问题

| 问题类型 | V1 | V2 | V3 解决方案 |
|---------|----|----|-------------|
| 命名不统一 | ✅ | ✅ | 统一 XiYuan 前缀 |
| 路径冗余 | ❌ | ✅ | 禁止 `a/a/` 结构 |
| 嵌套过深 | ❌ | ✅ | 最多 3 层 |
| 模块重复 | ❌ | ✅ | 模块唯一 |
| 层级混乱 | ✅ | ✅ | 分层清晰 |
| 文档缺失 | ✅ | ✅ | 强制注释 |

---

## 四、可复用模块映射表 (V2 → V3)

| V2 路径 | V3 目标路径 | 功能说明 |
|---------|-------------|----------|
| `src/protocol/xiyuan_imap/client.lua` | `src/xiyan/protocol/XiYuanIMAP.lua` | IMAP 客户端 |
| `src/protocol/xiyuan_smtp/client.lua` | `src/xiyan/protocol/XiYuanSMTP.lua` | SMTP 客户端 |
| `src/protocol/xiyuan_oauth/oauth2.lua` | `src/xiyan/protocol/XiYuanOAuth2.lua` | OAuth 2.0 |
| `src/xiyuan/xiyuan_e2ee/init.lua` | `src/xiyan/crypto/XiYuanE2EE.lua` | E2EE 核心 |
| `src/xiyuan/xiyuan_e2ee/.../key.lua` | `src/xiyan/crypto/XiYuanKey.lua` | 密钥管理 |
| `src/xiyuan/xiyuan_e2ee/.../armor.lua` | `src/xiyan/crypto/XiYuanArmor.lua` | ASCII Armor |
| `src/storage/xiyuan_db/db.lua` | `src/xiyan/storage/XiYuanDB.lua` | 数据库 |
| `src/storage/xiyuan_index/` | `src/xiyan/storage/XiYuanIndex.lua` | 索引 |
| `src/xiyuan/xiyuan_utils/string.lua` | `src/xiyan/core/XiYuanUtils.lua` (部分) | 字符串工具 |
| `src/xiyuan/xiyuan_crypto/base64.lua` | `src/xiyan/crypto/XiYuanBase64.lua` | Base64 |
| `src/xiyuan/xiyuan_net/encode.lua` | `src/xiyan/core/XiYuanUtils.lua` (部分) | 编码工具 |

---

## 五、V3 实现建议

### 5.1 直接复用 (可直接移植)

```
src/xiyan/
├── protocol/
│   ├── XiYuanIMAP.lua       # 移植自 V2 protocol/xiyuan_imap/
│   ├── XiYuanSMTP.lua       # 移植自 V2 protocol/xiyuan_smtp/
│   └── XiYuanOAuth2.lua     # 移植自 V2 protocol/xiyuan_oauth/
├── crypto/
│   ├── XiYuanE2EE.lua       # 移植自 V2 xiyuan_e2ee/init.lua
│   ├── XiYuanKey.lua        # 移植自 V2 xiyuan_e2ee/key.lua
│   ├── XiYuanArmor.lua      # 移植自 V2 xiyuan_e2ee/armor.lua
│   └── XiYuanBase64.lua     # 移植自 V2 xiyuan_crypto/base64.lua
└── storage/
    └── XiYuanDB.lua         # 移植自 V2 storage/xiyuan_db/db.lua
```

### 5.2 参考实现 (基于 V2 重写)

```
src/xiyan/
├── core/
│   └── XiYuanUtils.lua      # 参考 V2 xiyuan_utils/string.lua
├── crypto/
│   ├── XiYuanTLS.lua       # 参考 V2 xiyuan_net/tls.lua
│   └── XiYuanPGP.lua       # 参考 V2 xiyuan_e2ee/packet.lua
└── storage/
    └── XiYuanIndex.lua      # 参考 V2 storage/xiyuan_index/
```

### 5.3 全新实现 (V2 无可参考)

```
src/xiyan/
├── ui/
│   ├── XiYuanGUIApp.lua    # 全新实现 (Proton Mail 风格)
│   ├── XiYuanTUIApp.lua    # 全新实现
│   └── XiYuanTheme.lua      # 全新实现
└── service/
    └── XiYuanPlugin.lua    # 全新实现 (插件系统)
```

---

## 六、问题检查脚本

```bash
#!/bin/bash
# V3 项目自检脚本

cd "$(dirname "$0")"

echo "=== V3 项目自检 ==="
echo ""

# 1. 检查目录嵌套深度
echo "1. 检查目录深度 (不超过 3 层):"
max_depth=$(find src -type d -printf '%d\n' | sort -rn | head -1)
if [ "$max_depth" -gt 3 ]; then
    echo "   ❌ 超过 3 层限制 (最大: $max_depth)"
    find src -type d -printf '%d %p\n' | awk '$1 > 3'
else
    echo "   ✅ 通过"
fi
echo ""

# 2. 检查路径冗余
echo "2. 检查路径冗余 (禁止 a/a/ 结构):"
found=0
while IFS= read -r dir; do
    base=$(basename "$dir")
    parent=$(basename "$(dirname "$dir")")
    if [[ "$base" == "$parent"* ]] || [[ "$base" == "$parent" ]]; then
        echo "   ❌ $dir"
        found=1
    fi
done < <(find src -type d -name "*_*" 2>/dev/null)
if [ $found -eq 0 ]; then
    echo "   ✅ 无冗余"
fi
echo ""

# 3. 检查文件名冗余
echo "3. 检查文件名冗余 (禁止 a/a_*.lua):"
found=0
while IFS= read -r file; do
    dir=$(basename "$(dirname "$file")")
    name=$(basename "$file" .lua)
    if [[ "$name" == "$dir"* ]]; then
        echo "   ❌ $file"
        found=1
    fi
done < <(find src -type f -name "*.lua" 2>/dev/null)
if [ $found -eq 0 ]; then
    echo "   ✅ 无冗余"
fi
echo ""

# 4. 检查命名规范
echo "4. 检查命名规范 (必须 XiYuan 前缀):"
found=0
while IFS= read -r file; do
    name=$(basename "$file" .lua)
    if [[ ! "$name" =~ ^XiYuan ]] && [[ "$name" != "init" ]] && [[ "$name" != "index" ]]; then
        echo "   ⚠️ $file (建议添加 XiYuan 前缀)"
        found=1
    fi
done < <(find src -type f -name "*.lua" 2>/dev/null)
if [ $found -eq 0 ]; then
    echo "   ✅ 通过"
fi
echo ""

echo "=== 自检完成 ==="
```

---

## 七、总结

### 可复用价值评估

| 层级 | 可复用度 | 主要模块 |
|------|----------|----------|
| 协议层 | ⭐⭐⭐⭐⭐ | IMAP, SMTP, OAuth2 |
| 加密层 | ⭐⭐⭐⭐⭐ | E2EE, Base64, Armor |
| 工具层 | ⭐⭐⭐⭐ | 字符串、表格、路径、时间 |
| 存储层 | ⭐⭐⭐⭐ | 数据库、索引、缓存 |
| 服务层 | ⭐⭐⭐ | 账户、邮件、搜索 |
| UI 层 | ⭐⭐ | 布局参考，代码不可复用 |

### V3 开发优先级

1. **Phase 1 (已完成)**: 核心框架 + 工具层
2. **Phase 2 (高优先级)**: 协议层 (直接复用 V2)
3. **Phase 3 (中优先级)**: 加密层 (直接复用 V2)
4. **Phase 4 (中优先级)**: 存储层 (基于 V2 重写)
5. **Phase 5 (待定)**: UI 层 (全新实现)

---

> 本报告由 Agent 在 V3 项目规划时生成
> 分析时间: 2026年4月
