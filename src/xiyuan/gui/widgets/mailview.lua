--[[
    xiyuan.gui.widgets.mailview
    邮件详情组件

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
local theme = require("xiyuan.gui.themes")

local state = {
    email = nil,
    decrypted = nil,
    listeners = {action = {}, close = {}}
}

function _M.is_encrypted()
    return state.email and state.email.encrypted == true
end

function _M.is_decrypted()
    return _M.is_encrypted() and state.decrypted ~= nil
end

function _M.decrypt(key)
    if not state.email or not state.email.encrypted then
        return false, "邮件未加密"
    end
    if not key or #key == 0 then
        return false, "需要解密密钥"
    end
    state.decrypted = {
        body = "[解密后的邮件内容]",
        subject = state.email.subject,
        from = state.email.from,
        to = state.email.to,
        timestamp = state.email.timestamp
    }
    return true
end

function _M.get_decrypted_content()
    if _M.is_decrypted() then return state.decrypted end
    return nil
end

function _M.lock()
    state.decrypted = nil
end

function _M.set_email(email)
    if state.email and state.email.id ~= email.id then
        _M.lock()
    end
    state.email = email
end

function _M.get_email() return state.email end

function _M.clear()
    _M.lock()
    state.email = nil
end

function _M.on_action(callback)
    table.insert(state.listeners.action, callback)
end

local function format_date(timestamp)
    if not timestamp then return "" end
    return os.date("%Y年%m月%d日 %H:%M", timestamp)
end

local function format_addresses(addrs)
    if not addrs or #addrs == 0 then return "" end
    local parts = {}
    for _, addr in ipairs(addrs) do
        local name = addr.name or addr.email or ""
        if name == addr.email then
            table.insert(parts, addr.email)
        else
            table.insert(parts, name .. " <" .. addr.email .. ">")
        end
    end
    return table.concat(parts, ", ")
end

local function get_file_icon(filename)
    if not filename then return "📄" end
    local ext = filename:match("%.([^.]+)$") or ""
    local icons = {
        pdf = "📕", doc = "📘", docx = "📘",
        xls = "📗", xlsx = "📗",
        zip = "📦", rar = "📦",
        txt = "📄", jpg = "🖼️", jpeg = "🖼️",
        png = "🖼️", gif = "🖼️",
        mp3 = "🎵", mp4 = "🎬"
    }
    return icons[ext:lower()] or "📎"
end

local function format_size(bytes)
    if not bytes then return "" end
    local units = {"B", "KB", "MB", "GB"}
    local size = bytes
    local i = 1
    while size >= 1024 and i < #units do
        size = size / 1024
        i = i + 1
    end
    return string.format("%.1f %s", size, units[i])
end

function _M.render()
    local t = theme.get_current()
    local html = {}
    local function c(key) return t[key] or "#000000" end

    if not state.email then
        table.insert(html, '<div class="empty"><div class="empty-icon">📧</div><div class="empty-text">选择一封邮件阅读</div></div>')
        table.insert(html, '<style>.empty{display:-webkit-box;-webkit-box-pack:center;-webkit-box-align:center;height:100vh;color:' .. c("text_tertiary") .. '}.empty-icon{font-size:64px;margin-bottom:16px}.empty-text{font-size:16px}</style>')
        return table.concat(html, "")
    end

    if _M.is_encrypted() and not _M.is_decrypted() then
        local bg = c("encrypted_bg")
        local border = c("encrypted_border")
        local text = c("encrypted_text")
        table.insert(html, '<div class="locked"><div class="lock-icon">🔒</div><h3>此邮件已加密</h3><p>这是一封端到端加密邮件，需要密钥才能查看内容。</p><div class="decrypt-form"><input type="password" id="decrypt-key" placeholder="输入解密密钥..."><button id="decrypt-btn">解密</button></div></div>')
        table.insert(html, '<style>.locked{display:-webkit-box;-webkit-box-pack:center;-webkit-box-align:center;-webkit-box-orient:vertical;height:100vh;padding:40px;text-align:center;background:' .. bg .. ';border:2px dashed ' .. border .. ';margin:20px}.lock-icon{font-size:64px;margin-bottom:24px}h3{color:' .. text .. ';font-size:20px;margin-bottom:8px}p{color:' .. c("text_secondary") .. ';margin-bottom:24px}.decrypt-form{display:-webkit-box;gap:8px;width:100%;max-width:400px}.decrypt-form input{flex:1;padding:12px 16px;border:1px solid ' .. border .. ';border-radius:8px;background:' .. c("input_bg") .. ';color:' .. c("input_text") .. '}.decrypt-form button{padding:12px 24px;border:none;border-radius:8px;background:' .. c("accent_success") .. ';color:white;cursor:pointer}</style>')
        return table.concat(html, "")
    end

    local email = state.decrypted or state.email
    local avatar = (email.from_name or email.from or "U"):sub(1, 1):upper()
    local sender_name = (email.from_name or email.from or "未知"):gsub("<", "&lt;"):gsub(">", "&gt;")
    local sender_email = (email.from or ""):gsub("<", "&lt;"):gsub(">", "&gt;")
    local subject = (email.subject or "(无主题)"):gsub("<", "&lt;"):gsub(">", "&gt;")
    local is_enc = state.email.encrypted

    table.insert(html, '<div class="mail-view"><div class="toolbar"><button class="btn" data-action="reply">↩️ 回复</button><button class="btn" data-action="forward">➡️ 转发</button><span style="flex:1"></span><button class="btn" data-action="delete">🗑️</button></div>')
    table.insert(html, '<div class="content"><div class="header"><h2>' .. subject .. '</h2>' .. (is_enc and '<span class="badge">🔒 端到端加密</span>' or '') .. '</div>')
    table.insert(html, '<div class="sender"><div class="avatar">' .. avatar .. '</div><div class="sender-info"><div class="sender-row"><span class="sender-name">' .. sender_name .. '</span><span class="sender-email">&lt;' .. sender_email .. '&gt;</span><span class="date">' .. format_date(email.timestamp) .. '</span></div><div class="recipient"><span class="label">收件人：</span><span>' .. format_addresses(email.to or {}):gsub("<", "&lt;"):gsub(">", "&gt;") .. '</span></div></div></div>')

    if email.attachments and #email.attachments > 0 then
        table.insert(html, '<div class="attachments"><div class="attach-header">📎 ' .. #email.attachments .. ' 个附件</div><div class="attach-list">')
        for _, att in ipairs(email.attachments) do
            table.insert(html, '<div class="attach-item"><span>' .. get_file_icon(att.filename) .. '</span><span class="att-name">' .. (att.filename or "未知"):gsub("<", "&lt;"):gsub(">", "&gt;") .. '</span><span class="att-size">' .. format_size(att.size) .. '</span></div>')
        end
        table.insert(html, '</div></div>')
    end

    table.insert(html, '<div class="body">' .. (email.body or ""):gsub("\n", "<br>") .. '</div></div></div>')

    local bg1 = c("bg_primary")
    local border1 = c("border")
    local text1 = c("text_primary")
    local text2 = c("text_secondary")
    local text3 = c("text_tertiary")
    local bg2 = c("bg_secondary")
    local link = c("text_link")
    local enc_bg = c("encrypted_bg")
    local enc_border = c("encrypted_border")
    local enc_text = c("encrypted_text")
    local info = c("accent_info")

    table.insert(html, '<style>.mail-view{flex:1;height:100vh;display:-webkit-box;-webkit-box-orient:vertical;background:' .. bg1 .. '}.toolbar{display:-webkit-box;-webkit-box-align:center;padding:12px 16px;border-bottom:1px solid ' .. border1 .. '}.btn{padding:8px 12px;border:none;border-radius:6px;background:transparent;cursor:pointer;font-size:14px;color:' .. text1 .. '}.btn:hover{background:' .. c("bg_hover") .. '}.content{flex:1;overflow-y:auto;padding:24px}.header{margin-bottom:20px}.header h2{font-size:20px;font-weight:600;color:' .. text1 .. ';margin:0 0 12px 0;display:-webkit-box;-webkit-box-align:center;gap:12px}.badge{display:inline;-webkit-box-align:center;padding:4px 8px;background:' .. enc_bg .. ';border:1px solid ' .. enc_border .. ';border-radius:4px;font-size:12px;color:' .. enc_text .. '}.sender{display:-webkit-box;gap:12px;margin-bottom:20px}.avatar{width:48px;height:48px;border-radius:50%;background:' .. info .. ';color:white;display:-webkit-box;-webkit-box-pack:center;-webkit-box-align:center;font-weight:600;font-size:18px;flex-shrink:0}.sender-row{display:-webkit-box;-webkit-box-align:center;gap:8px;margin-bottom:4px}.sender-name{font-weight:500;color:' .. text1 .. '}.sender-email{font-size:13px;color:' .. text2 .. '}.date{font-size:12px;color:' .. text2 .. ';margin-left:auto}.recipient{font-size:13px;color:' .. text2 .. '}.label{color:' .. text3 .. '}.attachments{background:' .. bg2 .. ';border-radius:8px;padding:12px 16px;margin-bottom:20px}.attach-header{display:-webkit-box;-webkit-box-align:center;gap:8px;margin-bottom:8px;font-size:13px;font-weight:500;color:' .. text1 .. '}.attach-list{display:-webkit-box;gap:8px;-webkit-box-lines:multiple;flex-wrap:wrap}.attach-item{display:-webkit-box;-webkit-box-align:center;gap:8px;padding:8px 12px;background:' .. bg1 .. ';border:1px solid ' .. border1 .. ';border-radius:6px;font-size:13px}.att-name{color:' .. link .. ';cursor:pointer}.att-size{color:' .. text3 .. ';font-size:12px}.body{font-size:14px;line-height:1.6;color:' .. text1 .. ';white-space:pre-wrap;word-wrap:break-word}</style>')

    return table.concat(html, "")
end

return _M
