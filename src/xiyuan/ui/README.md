--[[
    UI 三端统一接口文档 / UI Unified Interface Documentation

    三端模式: CLI / TUI / GUI
    Three modes: Command Line / Terminal UI / Graphical UI

================================================================================
使用方式 / Usage
================================================================================

    local ui = require("xiyuan.ui")

    -- 初始化
    ui.init({mode = "cli", theme = "dark"})

    -- 模式切换
    ui.set_mode("tui")  -- cli / tui / gui
    ui.get_mode()       -- 返回当前模式

================================================================================
输出接口 / Output Interface
================================================================================

    ui.success("操作成功")   -- 绿色 [OK]
    ui.error("错误信息")    -- 红色 [ERROR]
    ui.warning("警告提示")  -- 黄色 [WARN]
    ui.info("信息提示")     -- 青色 [INFO]
    ui.step("步骤进度")     -- 蓝色 [*]
    ui.print(text, opts)   -- 自定义打印

================================================================================
格式化接口 / Formatting Interface
================================================================================

    ui.sep(char, len)      -- 分隔符 (默认 = 60)
    ui.sep2()              -- 双线分隔符 ═══════════════
    ui.table(data, headers)-- 表格输出
    ui.kv(items)           -- 键值对输出
    ui.bar(data, max)      -- 进度条

================================================================================
交互接口 / Interactive Interface
================================================================================

    ui.input(prompt, default)     -- 文本输入
    ui.password(prompt)           -- 密码输入 (隐藏)
    ui.confirm(prompt, default)   -- 确认提示 (y/n)
    ui.select(prompt, items, idx) -- 选择菜单

================================================================================
进度接口 / Progress Interface
================================================================================

    ui.spinner_start(msg)  -- 开始旋转
    ui.spinner_update()    -- 更新
    ui.spinner_done(msg)   -- 完成 (绿色)
    ui.spinner_fail(msg)   -- 失败 (红色)

================================================================================
终端控制 / Terminal Control
================================================================================

    ui.clear()                  -- 清屏
    ui.exit(code)               -- 退出
    ui.exit_error(msg, code)   -- 错误退出
    ui.term_size()             -- 返回 {cols, rows}
    ui.truncate(str, max_len)  -- 截断字符串

================================================================================
TUI 专用接口 / TUI-only Interface
================================================================================

    ui.tui_header(title, width)        -- 标题栏
    ui.tui_sidebar(folders, cur, w)   -- 文件夹侧边栏
    ui.tui_email_list(emails, cur, w) -- 邮件列表
    ui.tui_email_view(email, w)        -- 邮件详情
    ui.tui_status_bar(info, w)         -- 状态栏
    ui.tui_compose(draft)              -- 编辑邮件
    ui.tui_menu(title, items)          -- 菜单

================================================================================
GUI 专用接口 / GUI-only Interface
================================================================================

    ui.gui_render()                    -- 渲染 HTML
    ui.gui_load_emails(folder, emails) -- 加载邮件
    ui.gui_load_demo_data()            -- 加载演示数据

================================================================================
邮件组件 / Email Components (统一)
================================================================================

    ui.render_email_list(emails, current)  -- 根据模式渲染邮件列表
    ui.render_email_view(email)            -- 根据模式渲染邮件详情
    ui.render_sidebar(folders, current)   -- 根据模式渲染侧边栏

================================================================================
主题控制 / Theme Control
================================================================================

    ui.set_theme("dark")   -- 设置主题
    ui.set_theme("light")  -- 设置主题
    ui.get_theme()         -- 获取当前主题
    ui.toggle_theme()      -- 切换主题

================================================================================
状态查询 / Status
================================================================================

    ui.status()  -- 返回 {mode, theme, initialized}

================================================================================
常量 / Constants
================================================================================

    ui.MODE   -- {CLI = "cli", TUI = "tui", GUI = "gui"}
    ui.COLOR  -- 颜色码 {RED = 31, GREEN = 32, ...}
    ui.STYLE  -- 样式码 {BOLD = 1, DIM = 2, ...}

================================================================================
示例 / Examples
================================================================================

-- CLI 模式
ui.init({mode = "cli", theme = "light"})
ui.success("邮件发送成功!")
ui.table(emails, {"发件人", "主题", "时间"})

-- TUI 模式
ui.init({mode = "tui", theme = "dark"})
ui.tui_header("汐源邮箱 v1.0")
ui.tui_sidebar(folders, current_folder)
ui.tui_email_list(emails, selected_idx)

-- GUI 模式
ui.init({mode = "gui", theme = "dark"})
local html = ui.gui_render()
print(html)

================================================================================
]]

local _M = {
    _VERSION = "1.0",
    MODE = {
        CLI = "cli",
        TUI = "tui",
        GUI = "gui",
    },
    COLOR = {
        RESET = 0,
        BLACK = 30,
        RED = 31,
        GREEN = 32,
        YELLOW = 33,
        BLUE = 34,
        MAGENTA = 35,
        CYAN = 36,
        WHITE = 37,
    },
    STYLE = {
        NORMAL = 0,
        BOLD = 1,
        DIM = 2,
        ITALIC = 3,
        UNDERLINE = 4,
    },
}

return _M
