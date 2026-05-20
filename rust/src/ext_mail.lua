-- ext_mail.lua — ext.mail_* 全局函数适配层
--
-- 将 Flutter ↔ Rust api.rs 调用的 ext.mail_* 桥接到
-- xiyan.service.XiYuanMail / XiYuanAccount 等服务类。
--
-- 此文件在 LuaHost 初始化时由 Rust 侧加载，
-- 覆盖 lib.rs register_mail_stubs 设置的 Rust 占位函数。

local json = require("ext.bindings.json")

-- ═══════════════════════════════════════════════════════════
-- 服务层加载（惰性，首次调用时尝试 require）
-- ═══════════════════════════════════════════════════════════

local _services = nil  -- { mail, account, search }
local _db_connected = false

local function ensure_services()
    if _services then return _services end
    _services = {}

    local ok, mod = pcall(require, "xiyan.service.XiYuanMail")
    if ok then _services.mail = mod end

    ok, mod = pcall(require, "xiyan.service.XiYuanAccount")
    if ok then _services.account = mod end

    ok, mod = pcall(require, "xiyan.search.XiYuanSearchEngine")
    if ok then _services.search = mod end

    -- 尝试从全局获取活跃账户实例（由 init.lua 在 init 阶段注入）
    if rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT") then
        _db_connected = true
    end

    return _services
end

-- ═══════════════════════════════════════════════════════════
-- 响应构造辅助
-- ═══════════════════════════════════════════════════════════

local function ok_response(data)
    return json.encode(data)
end

local function err_response(code, message)
    -- 空数组 = 无数据，前端通过字段存在性判断
    return json.encode({
        error = { code = code, message = message }
    })
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_list(folder, limit, offset) → JSON array
-- ═══════════════════════════════════════════════════════════

ext.mail_list = function(folder, limit, offset)
    limit = limit or 50
    offset = offset or 0
    folder = folder or "INBOX"

    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")

    if acct and acct.list_messages then
        -- 真实账户：委托查询
        local ok, result = pcall(acct.list_messages, acct, folder, nil, {
            limit = limit,
            offset = offset,
        })
        if ok and result then
            return json.encode(result)
        end
    end

    -- 无活跃账户：返回空数组（API 约定兼容 Rust MailInfo 反序列化）
    return "[]"
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_get(mail_id) → JSON object
-- ═══════════════════════════════════════════════════════════

ext.mail_get = function(mail_id)
    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")

    if acct and acct.get_message then
        local ok, result = pcall(acct.get_message, acct, nil, mail_id)
        if ok and result then
            return json.encode(result)
        end
    end

    return err_response("NO_ACCOUNT",
        "无法获取邮件详情: 账户未配置或邮件不存在。")
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_send(params) → JSON object {success, message}
-- ═══════════════════════════════════════════════════════════

ext.mail_send = function(params)
    local to = params.to
    local subject = params.subject
    if not to or #to == 0 then
        return json.encode({ success = false, message = "收件人不能为空" })
    end

    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")

    if acct and acct.send_message then
        local ok, result = pcall(acct.send_message, acct, {
            to = to,
            subject = subject or "",
            body = params.body or "",
            cc = params.cc,
        })
        if ok then
            return json.encode({ success = true, message = result })
        else
            return json.encode({ success = false, message = tostring(result) })
        end
    end

    return json.encode({
        success = false,
        message = "发送失败: 未配置 SMTP 账户。请在设置中配置发件服务器。"
    })
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_delete(mail_id) → boolean
-- ═══════════════════════════════════════════════════════════

ext.mail_delete = function(mail_id)
    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")

    if acct and acct.delete_message then
        local ok = pcall(acct.delete_message, acct, nil, mail_id)
        return ok
    end

    return false
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_search(query) → JSON object {mails, total}
-- ═══════════════════════════════════════════════════════════

ext.mail_search = function(query)
    if not query or #query == 0 then
        return json.encode({ mails = {}, total = 0 })
    end

    ensure_services()

    -- 优先使用搜索引擎（全文索引）
    if _services.search then
        local ok, result = pcall(_services.search.search, _services.search, query)
        if ok and result then
            return json.encode({ mails = result, total = #result })
        end
    end

    -- 降级到账户搜索
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")
    if acct and acct.list_messages then
        local ok, result = pcall(acct.list_messages, acct, nil,
            { keyword = query }, { limit = 50 })
        if ok and result then
            return json.encode({ mails = result, total = #result })
        end
    end

    return json.encode({ mails = {}, total = 0 })
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_toggle_star / ext.mail_toggle_read
-- ═══════════════════════════════════════════════════════════

local function toggle_flag(mail_id, flag)
    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")
    if acct and acct.add_flags then
        local ok = pcall(acct.add_flags, acct, nil, mail_id, flag)
        return ok
    end
    return false
end

ext.mail_toggle_star = function(mail_id)
    return toggle_flag(mail_id, "\\Flagged")
end

ext.mail_toggle_read = function(mail_id)
    return toggle_flag(mail_id, "\\Seen")
end

-- ═══════════════════════════════════════════════════════════
-- ext.mail_get_attachment(mail_id, filename) → JSON object
-- ═══════════════════════════════════════════════════════════

ext.mail_get_attachment = function(mail_id, filename)
    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")
    if not (acct and acct.get_message) then
        return err_response("NO_ACCOUNT", "账户未配置")
    end

    -- 获取完整邮件（含 MIME 原始内容）
    local ok, msg = pcall(acct.get_message, acct, nil, mail_id,
        "BODY[]")
    if not ok or not msg then
        return err_response("NOT_FOUND", "邮件不存在或无法获取")
    end

    local raw = msg.raw or msg.body
    if not raw then
        return err_response("EMPTY", "邮件内容为空")
    end

    -- 解析 MIME 提取附件
    if not _services.mail then
        return err_response("NO_PARSER", "MIME 解析器未加载")
    end

    local parsed = _services.mail:parse(raw)
    if not parsed or not parsed.attachments then
        return err_response("NO_ATTACHMENT", "该邮件没有附件")
    end

    -- 按文件名匹配或按索引查找
    local attachment = nil
    for i, att in ipairs(parsed.attachments) do
        if att.filename == filename or tostring(i) == filename then
            attachment = _services.mail:get_attachment(parsed, i)
            break
        end
    end

    if not attachment then
        return err_response("NO_ATTACHMENT",
            "附件 '" .. filename .. "' 不存在")
    end

    -- 内容保持 base64 编码（JSON 不能包含原始二进制）
    local content = attachment.content or ""
    return json.encode({
        filename = attachment.filename or filename,
        mime_type = attachment.content_type or "application/octet-stream",
        content_base64 = content,
        size = attachment.size or #content,
    })
end

-- ═══════════════════════════════════════════════════════════
-- ext.account_info() → JSON object {name, email, provider, connected}
-- ═══════════════════════════════════════════════════════════

ext.account_info = function()
    ensure_services()
    local acct = rawget(_G, "_XIYUAN_ACTIVE_ACCOUNT")

    if acct and acct.get_config then
        local cfg = acct:get_config()
        return json.encode({
            name = cfg.name or "未命名",
            email = cfg.email or "",
            provider = cfg.provider or "unknown",
            connected = acct:is_connected() or false,
        })
    end

    return json.encode({
        name = "未配置",
        email = "",
        provider = "none",
        connected = false,
    })
end

return {
    _VERSION = "3.5.0",
    _NAME = "ext_mail 适配层（委托 Lua 服务层）",
}
