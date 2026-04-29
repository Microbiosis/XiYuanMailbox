# UI 三端统一接口

统一 CLI / TUI / GUI 三端界面接口。

## 使用方式

```lua
local ui = require("xiyuan.ui")

-- 初始化
ui.init({mode = "cli", theme = "dark"})

-- 模式切换
ui.set_mode("tui")  -- cli / tui / gui
ui.get_mode()       -- 返回当前模式
```

## 输出接口

| 方法 | 说明 |
|------|------|
| `ui.success(msg)` | 成功信息 (绿色) |
| `ui.error(msg)` | 错误信息 (红色) |
| `ui.warning(msg)` | 警告信息 (黄色) |
| `ui.info(msg)` | 信息提示 (青色) |
| `ui.step(msg)` | 步骤进度 (蓝色) |

## 格式化接口

| 方法 | 说明 |
|------|------|
| `ui.sep(char, len)` | 分隔符 (默认 = 60) |
| `ui.sep2()` | 双线分隔符 |
| `ui.table(data, headers)` | 表格输出 |
| `ui.kv(items)` | 键值对输出 |
| `ui.bar(data, max)` | 进度条 |

## 交互接口

| 方法 | 说明 |
|------|------|
| `ui.input(prompt, default)` | 文本输入 |
| `ui.password(prompt)` | 密码输入 (隐藏) |
| `ui.confirm(prompt, default)` | 确认提示 (y/n) |
| `ui.select(prompt, items, idx)` | 选择菜单 |

## 进度接口

| 方法 | 说明 |
|------|------|
| `ui.spinner_start(msg)` | 开始旋转 |
| `ui.spinner_update()` | 更新 |
| `ui.spinner_done(msg)` | 完成 (绿色) |
| `ui.spinner_fail(msg)` | 失败 (红色) |

## 终端控制

| 方法 | 说明 |
|------|------|
| `ui.clear()` | 清屏 |
| `ui.exit(code)` | 退出 |
| `ui.term_size()` | 返回 `{cols, rows}` |
| `ui.truncate(str, max_len)` | 截断字符串 |

## TUI 专用接口

| 方法 | 说明 |
|------|------|
| `ui.tui_header(title, width)` | 标题栏 |
| `ui.tui_sidebar(folders, cur, w)` | 文件夹侧边栏 |
| `ui.tui_email_list(emails, cur, w)` | 邮件列表 |
| `ui.tui_email_view(email, w)` | 邮件详情 |
| `ui.tui_status_bar(info, w)` | 状态栏 |

## GUI 专用接口

| 方法 | 说明 |
|------|------|
| `ui.gui_render()` | 渲染 HTML |
| `ui.gui_load_emails(folder, emails)` | 加载邮件 |
| `ui.gui_load_demo_data()` | 加载演示数据 |

## 主题控制

```lua
ui.set_theme("dark")   -- 设置深色主题
ui.set_theme("light")   -- 设置浅色主题
ui.get_theme()          -- 获取当前主题
ui.toggle_theme()       -- 切换主题
```

## 常量

```lua
ui.MODE   -- {CLI = "cli", TUI = "tui", GUI = "gui"}
ui.COLOR  -- {RED = 31, GREEN = 32, YELLOW = 33, ...}
ui.STYLE  -- {BOLD = 1, DIM = 2, ITALIC = 3, ...}
```
