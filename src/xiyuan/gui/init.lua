--[[
    XiYuan Mail - GUI Module Entry
    汐源邮箱 - GUI 模块入口

    ProtonMail-style email client with modern UI.
    现代化界面的邮件客户端，灵感来自 ProtonMail。

    Features:
    - Dark/Light theme support
    - Sidebar navigation
    - Email list with preview
    - Encrypted email viewing
    - Responsive design

    Author: XiYuan Mail Team / 汐源邮箱团队
    Version: 1.0
]]
local _M = {
    _VERSION = "1.0",                -- Module version / 模块版本
    _DESCRIPTION = "XiYuan Mail GUI Module"  -- Module description / 模块描述
}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
_M.themes = require("xiyuan.gui.themes")              -- Theme system / 主题系统
_M.widgets = {
    sidebar = require("xiyuan.gui.widgets.sidebar"),  -- Sidebar component / 侧边栏组件
    maillist = require("xiyuan.gui.widgets.maillist"), -- Mail list component / 邮件列表组件
    mailview = require("xiyuan.gui.widgets.mailview")  -- Mail view component / 邮件详情组件
}
_M.app = require("xiyuan.gui.app")                    -- Main application / 主应用

-- ============================================================================
-- Public API / 公共 API
-- ============================================================================

--- Create application instance / 创建应用实例
--- @param options table Application options / 应用选项
--- @return table Application instance / 应用实例
function _M.create_app(options)
    return _M.app.init(options)
end

--- Render HTML output / 渲染 HTML 输出
--- @return string HTML content / HTML 内容
function _M.render()
    return _M.app.render()
end

--- Load emails into app / 加载邮件到应用
--- @param folder string Folder name / 文件夹名称
--- @param emails table Emails data / 邮件数据
function _M.load_emails(folder, emails)
    return _M.app.load_emails(folder, emails)
end

--- Toggle theme / 切换主题
function _M.toggle_theme()
    return _M.app.toggle_theme()
end

--- Set theme / 设置主题
--- @param name string Theme name ("dark" or "light") / 主题名称
function _M.set_theme(name)
    return _M.app.set_theme(name)
end

--- Get current theme / 获取当前主题
--- @return string Current theme / 当前主题
function _M.get_theme()
    return _M.app.get_theme()
end

-- ============================================================================
-- Demo Data / 演示数据
-- ============================================================================

--- Load demo data for testing / 加载演示数据用于测试
function _M.load_demo_data()
    local demo_emails = {
        {
            id = "1",
            from = "alice@example.com",
            from_name = "Alice Chen / 陈爱丽丝",
            to = {{email = "user@xiyuan.io"}},
            subject = "项目进度汇报 / Project Progress",
            body = "你好，\n\n本周项目进度如下：\n\n1. 用户认证模块已完成\n2. 邮件收发功能开发中\n3. UI 设计稿已提交\n\n请查阅附件文档。",
            preview = "你好，本周项目进度...",
            timestamp = os.time() - 3600,
            read = false,
            starred = true,
            encrypted = false,
            attachments = {{id = "att1", filename = "项目进度.docx", size = 1024000}}
        },
        {
            id = "2",
            from = "bob@company.org",
            from_name = "Bob Wang / 王大明",
            to = {{email = "user@xiyuan.io"}},
            subject = "会议邀请 - 周五下午3点 / Meeting Invitation",
            body = "Hi,\n\n邀请你参加本周五下午3点的产品评审会议。\n\n议程：\n- Q4 产品规划\n- 新功能讨论\n- 团队协作优化",
            preview = "邀请你参加本周五下午...",
            timestamp = os.time() - 7200,
            read = false,
            starred = false,
            encrypted = false,
            attachments = {}
        },
        {
            id = "3",
            from = "crypto@secure.net",
            from_name = "加密邮件 / Encrypted",
            to = {{email = "user@xiyuan.io"}},
            subject = "保密文件 / Confidential",
            body = "[此邮件已加密，需要密钥解密]\n[This email is encrypted, key required]",
            preview = "[此邮件已加密]",
            timestamp = os.time() - 86400,
            read = true,
            starred = false,
            encrypted = true,
            attachments = {}
        },
        {
            id = "4",
            from = "newsletter@tech.com",
            from_name = "技术周刊 / Tech Weekly",
            to = {{email = "user@xiyuan.io"}},
            subject = "本周技术热点 Top 5 / Tech Highlights",
            body = "本周技术热点：\n\n1. AI 大模型新进展\n2. WebAssembly 最新动态\n3. Rust 2024 路线图",
            preview = "本周技术热点：AI...",
            timestamp = os.time() - 172800,
            read = true,
            starred = false,
            encrypted = false,
            attachments = {}
        },
        {
            id = "5",
            from = "system@xiyuan.io",
            from_name = "系统通知 / System",
            to = {{email = "user@xiyuan.io"}},
            subject = "账户安全提醒 / Security Alert",
            body = "您的账户在新设备上登录。\n\n如果不是您本人操作，请立即修改密码。",
            preview = "您的账户在新设备上登录...",
            timestamp = os.time() - 259200,
            read = true,
            starred = true,
            encrypted = false,
            attachments = {}
        }
    }

    -- Load demo data into app / 将演示数据加载到应用
    _M.app.load_emails("inbox", demo_emails)

    -- Update sidebar / 更新侧边栏
    _M.widgets.sidebar.update_folder_counts({
        inbox = 5,
        drafts = 0,
        sent = 12,
        starred = 2,
        archive = 45,
        spam = 3,
        trash = 1
    })

    return demo_emails
end

return _M
