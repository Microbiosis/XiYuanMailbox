--[[
    xiyuan.gui
    GUI 模块入口 - ProtonMail 风格邮件客户端

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {
    _VERSION = "1.0.0",
    _DESCRIPTION = "汐源邮箱 GUI 模块"
}

_M.themes = require("xiyuan.gui.themes")
_M.widgets = {
    sidebar = require("xiyuan.gui.widgets.sidebar"),
    maillist = require("xiyuan.gui.widgets.maillist"),
    mailview = require("xiyuan.gui.widgets.mailview")
}
_M.app = require("xiyuan.gui.app")

function _M.create_app(options) return _M.app.init(options) end
function _M.render() return _M.app.render() end
function _M.load_emails(folder, emails) return _M.app.load_emails(folder, emails) end
function _M.toggle_theme() return _M.app.toggle_theme() end
function _M.set_theme(name) return _M.app.set_theme(name) end
function _M.get_theme() return _M.app.get_theme() end

function _M.load_demo_data()
    local demo_emails = {
        {
            id = "1",
            from = "alice@example.com",
            from_name = "Alice Chen",
            to = {{email = "user@xiyuan.io"}},
            subject = "项目进度汇报",
            body = "你好，\n\n本周的项目进度如下：\n\n1. 用户认证模块已完成\n2. 邮件收发功能开发中\n3. UI 界面设计稿已提交\n\n请查阅附件中的详细文档。\n\nBest regards,\nAlice",
            preview = "你好，本周的项目进度如下...",
            timestamp = os.time() - 3600,
            read = false,
            starred = true,
            encrypted = false,
            attachments = {{id = "att1", filename = "项目进度.docx", size = 1024000}}
        },
        {
            id = "2",
            from = "bob@company.org",
            from_name = "Bob Wang",
            to = {{email = "user@xiyuan.io"}},
            subject = "会议邀请 - 周五下午3点",
            body = "Hi,\n\n邀请你参加本周五下午3点的产品评审会议。\n\n议程：\n- Q4 产品规划\n- 新功能讨论\n- 团队协作优化\n\n请确认是否参加。\n\nThanks,\nBob",
            preview = "邀请你参加本周五下午3点的产品评审会议...",
            timestamp = os.time() - 7200,
            read = false,
            starred = false,
            encrypted = false,
            attachments = {}
        },
        {
            id = "3",
            from = "crypto@secure.net",
            from_name = "加密邮件",
            to = {{email = "user@xiyuan.io"}},
            subject = "保密文件",
            body = "[此邮件已加密，需要密钥解密]",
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
            from_name = "技术周刊",
            to = {{email = "user@xiyuan.io"}},
            subject = "本周技术热点 Top 5",
            body = "本周技术热点：\n\n1. AI 大模型新进展\n2. WebAssembly 最新动态\n3. Rust 2024 路线图\n4. 云原生技术趋势\n5. 前端框架新版本发布\n\n点击查看详细内容。",
            preview = "本周技术热点：1. AI 大模型新进展...",
            timestamp = os.time() - 172800,
            read = true,
            starred = false,
            encrypted = false,
            attachments = {}
        },
        {
            id = "5",
            from = "system@xiyuan.io",
            from_name = "系统通知",
            to = {{email = "user@xiyuan.io"}},
            subject = "您的账户安全提醒",
            body = "尊敬的用户：\n\n我们检测到您的账户在新设备上登录。\n\n登录信息：\n- 时间：2024-01-15 10:30\n- 地点：北京\n- 设备：Windows Chrome\n\n如果不是您本人操作，请立即修改密码。",
            preview = "我们检测到您的账户在新设备上登录...",
            timestamp = os.time() - 259200,
            read = true,
            starred = true,
            encrypted = false,
            attachments = {}
        }
    }

    local demo_counts = {
        inbox = 3, drafts = 0, sent = 12,
        starred = 2, archive = 5, spam = 1, trash = 0
    }

    _M.app.set_account({
        email = "user@xiyuan.io",
        display_name = "汐源用户",
        avatar = "U"
    })

    _M.app.set_folder_counts(demo_counts)
    _M.app.load_emails("inbox", demo_emails)

    return true
end

return _M
