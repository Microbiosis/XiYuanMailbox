--[[
    XiYuan Mail - Mail View Widget
    汐源邮箱 - 邮件详情组件

    Displays email content with encryption support.
    显示邮件内容，支持加密邮件解锁功能。

    Features:
    - Email header display (from, to, subject, date)
    - HTML/Plain text content rendering
    - Attachment display and download
    - Encrypted email unlock interface
    - Reply/Forward actions
    - Event callbacks

    Author: XiYuan Mail Team / 汐源邮箱团队
    Version: 1.0
]]
local _M = {}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local theme = require("xiyuan.gui.themes")  -- Theme module / 主题模块

-- ============================================================================
-- Component State / 组件状态
-- ============================================================================
local state = {
    email = nil,                   -- Current email / 当前邮件
    decrypted = nil,               -- Decrypted content / 解密内容
    listeners = {                  -- Event listeners / 事件监听器
        action = {},               -- Action callback / 操作回调
        close = {}                 -- Close callback / 关闭回调
    }
}

-- ============================================================================
-- Encryption State / 加密状态
-- ============================================================================

--- Check if email is encrypted / 检查邮件是否加密
--- @return boolean Is encrypted / 是否加密
function _M.is_encrypted()
    return state.email and state.email.encrypted == true
end

--- Check if email is decrypted / 检查邮件是否已解密
--- @return boolean Is decrypted / 是否已解密
function _M.is_decrypted()
    return _M.is_encrypted() and state.decrypted ~= nil
end

--- Decrypt email / 解密邮件
--- @param key string Decryption key / 解密密钥
--- @return boolean Success / 成功
--- @return string|nil Error / 错误
function _M.decrypt(key)
    if not state.email or not state.email.encrypted then
        return false, "邮件未加密 / Email not encrypted"
    end
    if not key or #key == 0 then
        return false, "需要解密密钥 / Key required"
    end
    -- Simulate decryption / 模拟解密
    state.decrypted = {
        body = "[解密后的邮件内容 / Decrypted content]",
        subject = state.email.subject,
        from = state.email.from,
        to = state.email.to,
        timestamp = state.email.timestamp
    }
    return true
end

--- Get decrypted content / 获取解密内容
--- @return table|nil Decrypted content / 解密内容
function _M.get_decrypted_content()
    if _M.is_decrypted() then
        return state.decrypted
    end
    return nil
end

--- Lock email (clear decryption) / 锁定邮件（清除解密）
function _M.lock()
    state.decrypted = nil
end

-- ============================================================================
-- Email Content / 邮件内容
-- ============================================================================

--- Set current email / 设置当前邮件
--- @param email table Email data / 邮件数据
function _M.set_email(email)
    state.email = email
    state.decrypted = nil  -- Reset decryption on new email / 新邮件重置解密
end

--- Get current email / 获取当前邮件
--- @return table|nil Current email / 当前邮件
function _M.get_email()
    return state.email
end

--- Get email body / 获取邮件正文
--- @return string Email body / 邮件正文
function _M.get_body()
    if _M.is_encrypted() and not _M.is_decrypted() then
        return "[此邮件已加密，请输入密钥解锁 / Encrypted - enter key to unlock]"
    end
    if _M.is_decrypted() then
        return state.decrypted.body
    end
    return state.email and state.email.body or ""
end

-- ============================================================================
-- Action Handlers / 操作处理
-- ============================================================================

--- Reply to email / 回复邮件
function _M.reply()
    for _, callback in ipairs(state.listeners.action) do
        callback("reply", state.email)
    end
end

--- Reply to all / 全部回复
function _M.reply_all()
    for _, callback in ipairs(state.listeners.action) do
        callback("reply_all", state.email)
    end
end

--- Forward email / 转发邮件
function _M.forward()
    for _, callback in ipairs(state.listeners.action) do
        callback("forward", state.email)
    end
end

--- Delete email / 删除邮件
function _M.delete()
    for _, callback in ipairs(state.listeners.action) do
        callback("delete", state.email)
    end
end

--- Archive email / 归档邮件
function _M.archive()
    for _, callback in ipairs(state.listeners.action) do
        callback("archive", state.email)
    end
end

--- Close view / 关闭视图
function _M.close()
    state.email = nil
    state.decrypted = nil
    for _, callback in ipairs(state.listeners.close) do
        callback()
    end
end

-- ============================================================================
-- Event Listeners / 事件监听
-- ============================================================================

--- Register action callback / 注册操作回调
--- @param callback function Callback function / 回调函数
function _M.on_action(callback)
    table.insert(state.listeners.action, callback)
end

--- Register close callback / 注册关闭回调
--- @param callback function Callback function / 回调函数
function _M.on_close(callback)
    table.insert(state.listeners.close, callback)
end

-- ============================================================================
-- Rendering / 渲染
-- ============================================================================

--- Format full date / 格式化完整日期
--- @param timestamp number Unix timestamp / Unix 时间戳
--- @return string Formatted date / 格式化的日期
function _M.format_full_date(timestamp)
    if not timestamp then return "" end
    return os.date("%Y-%m-%d %H:%M:%S", timestamp)
end

--- Render encrypted unlock UI / 渲染加密解锁界面
--- @param lang string Language code / 语言代码
--- @return string HTML content / HTML 内容
function _M.render_unlock_ui(lang)
    lang = lang or "zh"
    return string.format([[
<div class="encrypted-overlay">
    <div class="encrypted-icon">🔒</div>
    <h3>%s</h3>
    <p>%s</p>
    <input type="password" class="decrypt-key-input" placeholder="%s">
    <button class="decrypt-btn">%s</button>
</div>
    ]],
        lang == "zh" and "端到端加密邮件" or "End-to-End Encrypted",
        lang == "zh" and "此邮件已加密，需要密钥解锁" or "This email is encrypted, enter key to unlock",
        lang == "zh" and "输入解密密钥..." or "Enter decryption key...",
        lang == "zh" and "解锁 / Unlock" or "Unlock"
    )
end

--- Render email view HTML / 渲染邮件视图 HTML
--- @param lang string Language code ("zh" or "en") / 语言代码
--- @return string HTML content / HTML 内容
function _M.render(lang)
    lang = lang or "zh"

    if not state.email then
        return '<div class="mail-view-empty">' ..
            (lang == "zh" and "选择一封邮件查看 / Select an email to view" or "Select an email to view") ..
            '</div>'
    end

    local html = {}

    -- Header / 头部
    table.insert(html, '<div class="mail-view">')

    -- Toolbar / 工具栏
    table.insert(html, '    <div class="mail-view-toolbar">')
    table.insert(html, string.format('        <button class="toolbar-btn reply" data-action="reply">↩️ %s</button>',
        lang == "zh" and "回复" or "Reply"))
    table.insert(html, string.format('        <button class="toolbar-btn forward" data-action="forward">↪️ %s</button>',
        lang == "zh" and "转发" or "Forward"))
    table.insert(html, string.format('        <button class="toolbar-btn archive" data-action="archive">📦 %s</button>',
        lang == "zh" and "归档" or "Archive"))
    table.insert(html, string.format('        <button class="toolbar-btn delete" data-action="delete">🗑️ %s</button>',
        lang == "zh" and "删除" or "Delete"))
    table.insert(html, '    </div>')

    -- Email header / 邮件头
    table.insert(html, '    <div class="mail-view-header">')
    table.insert(html, string.format('        <h2 class="mail-subject">%s</h2>',
        state.email.subject or (lang == "zh" and "(无主题)" or "(No Subject)")))
    table.insert(html, '        <div class="mail-meta">')
    table.insert(html, string.format('            <span class="mail-from"><strong>%s</strong> &lt;%s&gt;</span>',
        state.email.from_name or state.email.from or "",
        state.email.from or ""))
    table.insert(html, string.format('            <span class="mail-date">%s</span>',
        _M.format_full_date(state.email.timestamp)))
    table.insert(html, '        </div>')
    table.insert(html, '    </div>')

    -- Encrypted or normal content / 加密或正常内容
    if _M.is_encrypted() and not _M.is_decrypted() then
        table.insert(html, '    <div class="mail-view-body encrypted">')
        table.insert(html, _M.render_unlock_ui(lang))
        table.insert(html, '    </div>')
    else
        table.insert(html, '    <div class="mail-view-body">')
        table.insert(html, '        <pre>' .. (_M.get_body()) .. '</pre>')
        table.insert(html, '    </div>')
    end

    -- Attachments / 附件
    if state.email.attachments and #state.email.attachments > 0 then
        table.insert(html, '    <div class="mail-view-attachments">')
        table.insert(html, string.format('        <h4>%s</h4>',
            lang == "zh" and "附件" or "Attachments"))
        for _, att in ipairs(state.email.attachments) do
            table.insert(html, string.format(
                '            <div class="attachment-item">📎 %s <span class="att-size">(%s)</span></div>',
                att.filename or att.name or "",
                _M.format_size(att.size or 0)
            ))
        end
        table.insert(html, '    </div>')
    end

    table.insert(html, '</div>')

    return table.concat(html, "\n")
end

--- Format file size / 格式化文件大小
--- @param bytes number Size in bytes / 字节大小
--- @return string Formatted size / 格式化的大小
function _M.format_size(bytes)
    if bytes < 1024 then
        return bytes .. " B"
    elseif bytes < 1024 * 1024 then
        return string.format("%.1f KB", bytes / 1024)
    else
        return string.format("%.1f MB", bytes / (1024 * 1024))
    end
end

return _M
