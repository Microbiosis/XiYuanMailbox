# 汐源邮箱 v2.0.0-Beta3 发布说明

> 版本：2.0.0-beta.3
> 发布日期：2025-01-01
> 许可证：MIT

---

## 版本亮点

### 功能完善

- **邮件归档** - 自动归档规则、快捷键支持
- **签名管理** - 多签名支持、快捷插入、导入导出
- **邮件筛选器** - 条件规则、自动分类、移动、标记
- **Markdown 编辑** - 撰写支持、实时预览、MIME 导出

### 剩余问题清理

| 状态 | Beta2 | Beta3 |
|------|-------|-------|
| 严重缺陷 | 0 | 0 |
| 高优先级 | 0 | 0 |
| 中优先级 | 1 | 0 |
| 低优先级 | 1 | 0 |
| 建议改进 | 7 | 3 |
| **总计** | **9** | **3** |

---

## 新增功能详情

### 邮件归档（D-006）

```lua
-- 创建归档管理器
local archive = xiyuan.archive.new(mailbox)

-- 单封归档
archive:archive_mail(mail)

-- 批量归档
local result = archive:archive_batch(mails)

-- 自动归档规则
archive:add_auto_archive_rule({
    name = "已读旧邮件",
    conditions = {
        { field = "flags", op = "contains", value = "\\SEEN" },
        { field = "age", op = "gt", value = 30 }
    },
    target = "archive"
})

-- 执行自动归档
archive:run_auto_archive("INBOX")
```

### 签名管理（D-007）

```lua
-- 创建签名
local sig_mgr = xiyuan.signature.new(storage)

sig_mgr:create({
    name = "工作签名",
    text = "Best regards,\nJohn Doe\nCompany Inc.",
    shortcuts = { "--work", "-w" }
})

-- 使用签名
local content = sig_mgr:apply(mail_text)

-- 按快捷方式插入
local sig = sig_mgr:get_by_shortcut("--work")
```

### 邮件筛选器（D-009）

```lua
-- 创建筛选器引擎
local filter = xiyuan.filter.new(mailbox, storage)

filter:create({
    name = "垃圾邮件过滤",
    conditions = {
        { field = "from", op = "matches", value = "noreply|spam" }
    },
    condition_logic = "any",
    actions = {
        { type = "move", value = "[Gmail]/Spam" },
        { type = "mark_read", value = true }
    }
})

-- 执行筛选
local result = filter:execute(mail)
```

### Markdown 编辑（D-011）

```lua
-- 创建编辑器
local editor = xiyuan.markdown.new_editor()

-- 设置内容
editor:set_text("# 会议纪要\n\n讨论了**重要**事项。")

-- 转换为 HTML
local html = editor:to_html()

-- 快捷键格式化
local formatted = editor:format_shortcut("Ctrl+B", "选中文本")

-- 导出为 MIME
local mime = editor:export_mime("to@example.com", "会议纪要")
```

---

## 已知问题

| ID | 问题 | 状态 | 计划 |
|----|------|------|------|
| C-008 | 附件预览格式少 | 规划中 | v2.0.0-stable |
| D-008 | 联系人头像 | 规划中 | v2.0.0-stable |
| D-010 | 日历集成 | 规划中 | v2.1.0 |
| D-012 | 邮件合并发送 | 规划中 | v2.1.0 |
| B-005 | OAuth 令牌刷新竞态 | 规划中 | v2.0.0-stable |

这些问题已记录在案，将在后续版本中逐步解决。

---

## 升级路径

### 从 Beta1/Beta2 升级

```bash
# 备份配置
cp -r ~/.config/xiyuan ~/.config/xiyuan.bak

# 停止运行

# 安装 Beta3
cd releases
tar zxf xiyuan-mailbox-2.0.0-beta.3-linux-x64.tar.gz
./install.sh

# 启动
xiyuan
```

---

## 质量指标

| 指标 | Beta1 | Beta2 | Beta3 | 目标 |
|------|-------|-------|-------|------|
| 缺陷总数 | 27 | 9 | 3 | ≤5 |
| 高优先级 | 2 | 0 | 0 | 0 |
| 中优先级 | 5 | 1 | 0 | 0 |
| 功能完成度 | 85% | 95% | 98% | 100% |
| 测试覆盖率 | 85% | 90% | 95% | 98% |
| 性能达标率 | 90% | 95% | 98% | 100% |

---

## 下载

| 文件 | 平台 | 大小 |
|------|------|------|
| xiyuan-mailbox-2.0.0-beta.3-linux-x64.tar.gz | Linux x64 | ~52MB |
| xiyuan-mailbox-2.0.0-beta.3-macos-universal.tar.gz | macOS | ~57MB |
| xiyuan-mailbox-2.0.0-beta.3-windows-x64.tar.gz | Windows x64 | ~54MB |

---

## 路线图

| 版本 | 状态 | 目标 |
|------|------|------|
| v2.0.0-beta.1 | ✅ 已发布 | 初始测试 |
| v2.0.0-beta.2 | ✅ 已发布 | 稳定性 |
| v2.0.0-beta.3 | ← 当前 | 功能完善 |
| v2.0.0-rc1 | 📅 计划 | 发布候选 |
| v2.0.0 | 📅 计划 | 正式发布 |
| v2.1.0 | 📅 规划 | 功能增强 |

---

## 致谢

感谢所有参与测试和反馈的贡献者！

---

*Beta 测试阶段即将结束，期待 v2.0.0-rc1！*
