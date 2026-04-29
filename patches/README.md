# 汐源邮箱补丁索引

> 补丁文件统一命名规范：`xiyuan_patch_<功能>_<版本>.lua`

---

## 补丁概览

| 文件名 | 版本 | 类型 | 说明 |
|--------|------|------|------|
| `xiyuan_patch_idle_reconnect_beta2.lua` | Beta2 | 修复 | IMAP IDLE 断线重连 |
| `xiyuan_patch_event_listener_beta2.lua` | Beta2 | 修复 | 事件监听器内存泄漏 |
| `xiyuan_patch_config_merge_beta2.lua` | Beta2 | 修复 | 配置热重载深度合并 |
| `xiyuan_patch_search_escape_beta2.lua` | Beta2 | 修复 | 搜索特殊字符转义 |
| `xiyuan_patch_archive_beta3.lua` | Beta3 | 功能 | 邮件归档系统 |
| `xiyuan_patch_signature_beta3.lua` | Beta3 | 功能 | 多签名管理 |
| `xiyuan_patch_filter_beta3.lua` | Beta3 | 功能 | 邮件筛选器 |
| `xiyuan_patch_markdown_beta3.lua` | Beta3 | 功能 | Markdown 编辑器 |
| `xiyuan_patch_oauth_sync_rc1.lua` | RC1 | 修复 | OAuth 令牌同步 |
| `xiyuan_patch_attachment_viewer_rc1.lua` | RC1 | 功能 | 附件预览增强 |

---

## Beta2 修复补丁

### 1. xiyuan_patch_idle_reconnect_beta2.lua

**功能：** IMAP IDLE 断线重连

**解决的问题：**
- 网络断开后 IDLE 连接无法恢复
- 长时间空闲导致服务器主动断开
- 缺少心跳检测机制

**核心机制：**
- 60 秒心跳检测
- 自动重连（最多 5 次）
- 指数退避策略

---

### 2. xiyuan_patch_event_listener_beta2.lua

**功能：** 事件监听器内存泄漏修复

**解决的问题：**
- 事件监听器未正确释放
- 长期运行导致内存持续增长

**核心机制：**
- 弱引用追踪
- `destroy()` 方法清理
- 一次性监听器自动移除

---

### 3. xiyuan_patch_config_merge_beta2.lua

**功能：** 配置热重载深度合并

**解决的问题：**
- 嵌套配置无法正确合并
- 热重载丢失部分配置

**核心机制：**
- 递归深度合并
- 嵌套路径操作（get/set/delete）
- 配置回滚管理器

---

### 4. xiyuan_patch_search_escape_beta2.lua

**功能：** 搜索特殊字符转义

**解决的问题：**
- 搜索包含特殊字符导致查询失败
- 正则表达式注入风险

**核心机制：**
- 三种转义模式（pattern/LIKE/IMAP）
- 搜索语法解析器
- 安全验证

---

## Beta3 功能补丁

### 5. xiyuan_patch_archive_beta3.lua

**功能：** 邮件归档系统

**核心功能：**
- 单封/批量归档
- 自动归档规则引擎
- 预设规则模板
- 归档统计

---

### 6. xiyuan_patch_signature_beta3.lua

**功能：** 多签名管理

**核心功能：**
- 多签名支持
- 快捷键快速插入
- 签名导入导出
- HTML/纯文本签名

---

### 7. xiyuan_patch_filter_beta3.lua

**功能：** 邮件筛选器

**核心功能：**
- 条件匹配引擎
- 15+ 操作类型
- 10+ 条件操作符
- 预设筛选器

---

### 8. xiyuan_patch_markdown_beta3.lua

**功能：** Markdown 编辑器

**核心功能：**
- Markdown → HTML 渲染
- 快捷键格式化
- MIME 格式导出
- 撤销/重做

---

## RC1 补丁

### 9. xiyuan_patch_oauth_sync_rc1.lua

**功能：** OAuth 令牌同步

**解决的问题：**
- 多线程同时刷新令牌导致竞态
- 可能出现 401 认证失败

**核心机制：**
- 令牌刷新锁
- 单例刷新模式
- 请求队列化
- 自动重试

---

### 10. xiyuan_patch_attachment_viewer_rc1.lua

**功能：** 附件预览增强

**新增预览格式：**
- 纯文本（30+ 格式）
- 代码文件（语法高亮）
- JSON/XML 格式化
- HTML 原始内容

---

## 使用方法

### 加载单个补丁

```lua
-- 在初始化时加载
local patch = require("patches.xiyuan_patch_idle_reconnect_beta2")
patch.apply()  -- 应用补丁
```

### 加载所有补丁

```lua
-- patches/init.lua 或启动脚本中
local patches = require("patches")
patches.load_all()
```

### 检查已加载的补丁

```lua
local loaded = patches.get_loaded()
for name, version in pairs(loaded) do
    print(name, version)
end
```

---

## 版本历史

| 版本 | 补丁数 | 日期 |
|------|--------|------|
| Beta2 | 4 | 2025-04 |
| Beta3 | 4 | 2025-04 |
| RC1 | 2 | 2025-04 |
| **总计** | **10** | - |

---

*「汐之渊深，源之流长」*
