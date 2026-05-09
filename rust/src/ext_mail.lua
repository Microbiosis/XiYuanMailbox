-- ext_mail.lua — ext.mail_* 全局函数适配层
--
-- 将 Flutter ↔ Rust api.rs 调用的 ext.mail_* 桥接到
-- xiyuan.service.XiYuanMail 等服务类。
--
-- 此文件在 LuaHost 初始化时通过 Rust 侧加载，
-- 覆盖 lib.rs 中 register_mail_stubs 设置的 Rust 占位函数。

local json = require("ext.bindings.json")

-- ═══════════════════════════════════════════════════════════
-- 内部辅助
-- ═══════════════════════════════════════════════════════════

-- 尝试加载 xiyan 服务类（V3.4.0 嵌入模式下可能不存在）
local function try_service(name)
    local ok, mod = pcall(require, "xiyan.service." .. name)
    if ok then
        return mod
    end
    return nil
end

local XiYuanMail = try_service("XiYuanMail")
local XiYuanAccount = try_service("XiYuanAccount")

-- ═══════════════════════════════════════════════════════════
-- ext.mail_list(folder, limit, offset) → JSON array
-- ═══════════════════════════════════════════════════════════

ext.mail_list = function(folder, limit, offset)
    -- TODO: 账户系统接入后，通过 XiYuanAccount.list_messages() 获取真实数据
    -- 当前返回适配层占位数据，JSON 格式与 Rust MailInfo 结构体一致
    limit = limit or 50
    offset = offset or 0
    folder = folder or "INBOX"

    local mails = {}
    -- 生成占位邮件，字段对齐 rust/src/api.rs MailInfo 结构体
    for i = 1, math.min(limit, 3) do
        local idx = offset + i
        table.insert(mails, {
            id = "mail-" .. folder:lower() .. "-" .. idx,
            message_id = "<Coral-" .. idx .. "@xiyan.dev>",
            from = "stub@xiyan.dev",
            to = "you@example.com",
            cc = nil,
            subject = "欢迎使用汐源邮箱 (" .. folder .. " #" .. idx .. ")",
            body = "这是 ext_mail.lua 适配层返回的占位邮件正文。\n\n"
                .. "架构层级: Flutter → frb → Rust → Lua (ext_mail.lua)\n"
                .. "下一步: 接入 IMAP/SMTP 获取真实邮件数据。\n\n"
                .. "EventBus 已就绪，过滤规则引擎待集成。",
            date = "2026-05-08T10:00:00Z",
            is_read = (idx % 2 == 0),
            is_starred = (idx == 1),
            tags = { "v3.4.0", "coral" },
            attachments = {}
        })
    end

    return json.encode(mails)
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_get(mail_id) → JSON object
-- ═══════════════════════════════════════════════════════════

ext.mail_get = function(mail_id)
    -- 尝试从内存缓存或数据库获取
    -- TODO: 接入 XiYuanAccount:get_message()
    return json.encode({
        id = mail_id,
        message_id = "<Coral-" .. mail_id .. "@xiyan.dev>",
        from = "stub@xiyan.dev",
        to = "you@example.com",
        cc = nil,
        subject = "邮件详情: " .. mail_id,
        body = "这是 ext_mail.lua 适配层返回的邮件详情正文。\n\n"
            .. "发件人: stub@xiyan.dev\n"
            .. "时间: 2026-05-08 10:00:00\n\n"
            .. "架构层级已验证:\n"
            .. "  Flutter → frb → Rust → Lua (ext_mail.lua)\n"
            .. "EventBus: 已就绪，可发布/订阅事件",
        date = "2026-05-08T10:00:00Z",
        is_read = true,
        is_starred = false,
        tags = { "v3.4.0" },
        attachments = {
            {
                filename = "welcome.txt",
                mime_type = "text/plain",
                size = 1024,
                content_id = nil
            }
        }
    })
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_send(params) → JSON object {success, message}
-- ═══════════════════════════════════════════════════════════

ext.mail_send = function(params)
    -- params: { to, subject, body, cc }
    -- TODO: 接入 XiYuanAccount:send_message()
    local to = params.to or "(无收件人)"
    local subject = params.subject or "(无主题)"

    return json.encode({
        success = true,
        message = "邮件已通过 ext_mail.lua 适配层发送"
            .. " | 收件人: " .. to
            .. " | 主题: " .. subject
    })
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_delete(mail_id) → boolean
-- ═══════════════════════════════════════════════════════════

ext.mail_delete = function(mail_id)
    -- TODO: 接入 XiYuanAccount:delete_message()
    -- 返回 Lua boolean (true)
    return true
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_search(query) → JSON object {mails, total}
-- ═══════════════════════════════════════════════════════════

ext.mail_search = function(query)
    -- 简单搜索实现：生成匹配的占位结果
    local results = {}

    if query and #query > 0 then
        table.insert(results, {
            id = "search-" .. query:gsub("%s+", "-"),
            message_id = "<search@xiyan.dev>",
            from = "search@xiyan.dev",
            to = "you@example.com",
            cc = nil,
            subject = "搜索结果: " .. query,
            body = "搜索匹配到的占位邮件。查询: " .. query,
            date = "2026-05-08T10:00:00Z",
            is_read = false,
            is_starred = false,
            tags = {},
            attachments = {}
        })
    end

    return json.encode({
        mails = results,
        total = #results
    })
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_toggle_star(mail_id) → boolean
-- ═══════════════════════════════════════════════════════════

ext.mail_toggle_star = function(mail_id)
    -- TODO: 接入 XiYuanAccount:update_message() 更新星标状态
    -- 当前适配层始终返回 true
    return true
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_toggle_read(mail_id) → boolean
-- ═══════════════════════════════════════════════════════════

ext.mail_toggle_read = function(mail_id)
    -- TODO: 接入 XiYuanAccount:update_message() 更新已读状态
    -- 当前适配层始终返回 true
    return true
end

-- ═══════════════════════════════════════════════════════════
-- ext.account_info() → JSON object {name, email, provider, connected}
-- ═══════════════════════════════════════════════════════════

ext.account_info = function()
    -- TODO: 从 XiYuanAccount 实例获取真实账户信息
    return json.encode({
        name = "汐源邮箱用户",
        email = "user@xiyan.dev",
        provider = "xiyan",
        connected = true
    })
end

-- 返回模块表（让 require("ext_mail") 可用）
return {
    _VERSION = "3.4.0",
    _NAME = "ext_mail 适配层",
}
