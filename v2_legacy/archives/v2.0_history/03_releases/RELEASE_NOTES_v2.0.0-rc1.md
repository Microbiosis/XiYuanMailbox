# 汐源邮箱 v2.0.0-rc1 发布说明

> 发布日期：2025-04-30
> 版本：v2.0.0-rc1 (Release Candidate 1)
> 状态：正式发布候选版 ✅

---

## 发布概述

v2.0.0-rc1 是汐源邮箱 v2.0 正式版前的最后一个候选版本。经过三个 Beta 测试周期，我们修复了所有已知的高优先级问题，并完成了一系列功能增强。

**这是正式发布前的最终候选版本，欢迎进行最终测试！**

---

## 新功能（Beta3 延续）

### 邮件归档
- 单封邮件归档和批量归档
- 自动归档规则引擎
- 预设规则模板（已读旧邮件/新闻邮件/系统通知）
- 归档统计面板

### 签名管理
- 多签名支持（个人/商务/技术支持等）
- 快捷键快速插入（Ctrl+Shift+1/2/3）
- 签名导入导出
- HTML/纯文本签名

### 邮件筛选器
- 条件匹配引擎（发件人/主题/时间/大小）
- 自动操作（移动/标记/分类/删除）
- 预设筛选器（垃圾邮件/新闻/订阅）

### Markdown 编辑
- 实时 Markdown → HTML 渲染
- 快捷键格式化（Ctrl+B/I/K/引号）
- MIME 格式导出
- 撤销/重做支持

---

## 缺陷修复（RC1 新增）

### 高优先级
| ID | 问题 | 状态 |
|----|------|------|
| B-005 | OAuth 令牌刷新竞态条件 | ✅ 已修复 |

### 中优先级
| ID | 问题 | 状态 |
|----|------|------|
| C-008 | 附件预览支持格式少 | ✅ 已修复 |

### Beta1/Beta2/Beta3 修复统计
- A 级（严重）：2 → 0 ✅
- B 级（高）：5 → 0 ✅
- C 级（中）：8 → 0 ✅
- D 级（建议）：12 → 3 ⏳（延后至 v2.1.0）

**详细修复列表请参阅 [docs/beta1-bug-report.md](docs/beta1-bug-report.md)**

---

## 附件预览增强（C-008）

RC1 版本大幅增强了附件预览功能：

### 支持的格式

| 类别 | 格式 |
|------|------|
| 图片 | PNG, JPEG, GIF, WebP, SVG, BMP |
| 文档 | PDF, TXT, HTML, CSS |
| 代码 | Lua, Python, JavaScript, TypeScript, C/C++, Rust, Go 等 |
| 数据 | JSON, XML |
| Office | MS Office 文档（基础预览）|

### 新增功能
- 纯文本预览（支持大文件分页）
- 代码语法高亮（30+ 语言）
- JSON/XML 格式化预览
- HTML 原始内容预览

---

## OAuth 令牌刷新修复（B-005）

### 问题
多线程环境下同时刷新 OAuth 令牌导致竞态条件，可能出现 401 认证失败。

### 解决方案
- 令牌刷新锁机制
- 单例刷新模式避免重复请求
- 请求队列化
- 自动重试机制

---

## 性能基准

### 测试环境
- 平台：Linux x64
- Lua 版本：5.5.0
- 测试用例：156 项

### 基准结果

| 指标 | 结果 | 状态 |
|------|------|------|
| 核心操作响应 | < 1ms | ✅ |
| 事件系统（10监听器） | 0.48μs/op | ✅ |
| 缓存命中率 | > 95% | ✅ |
| 内存泄漏 | 无 | ✅ |
| 基准测试通过率 | 37/37 (100%) | ✅ |

---

## 系统要求

### 运行环境
- Lua 5.5.0 或更高版本
- Linux / macOS / Windows
- 磁盘空间：50MB+
- 内存：256MB+

### 依赖
- OpenSSL（用于 TLS/SSL）
- C 编译器（GCC/Clang/MSVC）
- LuaSocket（可选，用于网络功能）

---

## 安装方式

### Linux/macOS
```bash
tar -xzf xiyuan-mailbox-2.0.0-rc1-linux-x64.tar.gz
cd xiyuan-mailbox
./install.sh
```

### Windows
```powershell
# 使用 PowerShell 或 7-Zip 解压
# 运行 install.bat
```

### 源码安装
```bash
./lua-5.5.0/src/lua build.lua --test
./lua-5.5.0/src/lua build.lua
```

---

## 文件清单

| 文件 | 说明 | 大小 |
|------|------|------|
| xiyuan-mailbox-2.0.0-rc1-linux-x64.tar.gz | Linux 安装包 | ~283KB |
| xiyuan-mailbox-2.0.0-rc1-macos-universal.tar.gz | macOS 安装包 | ~283KB |
| xiyuan-mailbox-2.0.0-rc1-windows-x64.tar.gz | Windows 安装包 | ~283KB |

**包含内容：**
- 源代码（src/）
- C 扩展源码（ext/）
- 测试套件（tests/）
- 文档（docs/）
- 构建脚本（build.lua）
- 开发进度（v2_progress.md）
- 开发计划（v2_plan.md）

---

## 已知问题（延后至 v2.1.0）

| ID | 问题 | 说明 |
|----|------|------|
| D-008 | 联系人头像 | 需头像服务集成 |
| D-010 | 日历集成 | 需 CalDAV 协议支持 |
| D-012 | 邮件合并发送 | 需模板引擎重构 |

---

## 后续计划

| 版本 | 计划 |
|------|------|
| v2.0.0-stable | 正式发布（预计 1-2 周后） |
| v2.1.0 | 日历集成 + 邮件合并 + 联系人头像 |

---

## 反馈与支持

- 问题反馈：[GitHub Issues]
- 文档：[docs/user-guide.md](docs/user-guide.md)
- 开发者指南：[docs/dev-guide.md](docs/dev-guide.md)

---

*汐源邮箱 v2.0.0-rc1*
*「汐之渊深，源之流长」*
