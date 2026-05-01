# XiYuan Mailbox v3.1.0 "Ocean" 发布说明

**发布日期**: 2026年5月  
**代号**: Ocean (潮汐)  
**版本**: 3.1.0

---

## 重要更新

### 插件系统 (Phase 1)

全新的插件架构，支持模块化扩展：

- **XiYuanPlugin** - 插件基类，提供统一的生命周期管理
- **XiYuanPluginSandbox** - 安全沙箱隔离，保护宿主安全
- **XiYuanPluginManager** - 插件管理器，支持热插拔

**支持插件类型**:
- `filter` - 邮件过滤
- `auth` - 认证扩展
- `storage` - 存储后端
- `ui` - UI 扩展
- `protocol` - 协议扩展

### 主题编辑器 (Phase 2)

可视化主题定制系统：

- **XiYuanTheme** - 主题数据模型，支持颜色、字体、布局
- **XiYuanThemeEditor** - 图形化主题编辑器
- TOML 格式导入导出
- 预设主题模板

### 搜索增强 (Phase 3)

强大的邮件搜索能力：

- **XiYuanSearchParser** - 高级搜索语法解析器
- **XiYuanSearchIndex** - 全文搜索索引
- **XiYuanSearchEngine** - 搜索引擎

**搜索语法支持**:
```
from:john subject:urgent is:unread date:2026-04
(from:alice OR from:bob) NOT subject:draft
```

### 模板系统 (Phase 4)

灵活的邮件模板引擎：

- **XiYuanTemplate** - 模板数据模型
- **XiYuanTemplateEngine** - 模板渲染引擎

**模板语法**:
```handlebars
{{name}}, 您好！

{{#if vip}}
  感谢您的惠顾，我们会提供专属服务。
{{else}}
  欢迎再次光临。
{{/if}}
```

### 拼写检查 (Phase 5)

智能拼写检查：

- **XiYuanDictionary** - 多语言词典 (en_US, zh_CN, ja_JP, ko_KR)
- **XiYuanSpellChecker** - 拼写检查器

**检查模式**:
- `NORMAL` - 普通检查
- `STRICT` - 严格检查
- `RELAXED` - 宽松检查

### 测试框架 (Phase 6)

高质量代码保证：

- **XiYuanTest** - Lua 5.5 原生测试框架
- **421+ 单元测试，100% 通过率**
- 支持 Mock 框架
- 覆盖核心模块、扩展模块、UI 组件

---

## 依赖要求

| 组件 | 最低版本 |
|------|----------|
| Lua | 5.5 |
| LuaJIT | 2.1 (可选) |
| OpenSSL | 1.1.0 |
| SQLite | 3.30 |

---

## 升级指南

### 从 v3.0 升级

v3.1.0 完全兼容 v3.0：
- 主题格式不变
- 配置文件兼容
- 插件 API 向后兼容

### 新增数据库表

```sql
CREATE TABLE IF NOT EXISTS plugins (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    version TEXT,
    enabled INTEGER DEFAULT 1
);

CREATE TABLE IF NOT EXISTS templates (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    content TEXT
);

CREATE TABLE IF NOT EXISTS custom_dictionary (
    word TEXT PRIMARY KEY,
    language TEXT
);
```

---

## 已知问题

暂无已知问题。

---

## 下载

- 源码: 待发布
- 文档: 待发布

---

## 致谢

感谢所有参与 v3.1.0 开发的团队成员和社区贡献者。

---

*XiYuan Mailbox Team*  
*2026年5月*


## Phase 12: 国际化与本地化

全面的国际化支持：

- **XiYuanI18n** - 国际化核心模块
  - 多语言支持 (zh_CN, en_US, ja_JP 等)
  - 翻译管理和回退机制
  - 复数形式处理
  - 参数替换

- **XiYuanLocale** - 本地化工具
  - 地区感知格式化
  - 数字、货币、日期、时间格式化
  - 电话号码格式化
  - 字节大小格式化

**支持地区**: CN, TW, HK, US, GB, JP, KR, DE, FR, ES, RU, BR

