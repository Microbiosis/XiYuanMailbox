--[[
    xiyuan.gui.widgets.sidebar
    侧边栏组件 - ProtonMail 风格导航

    包含：
    - 文件夹导航（收件箱、草稿、已发送等）
    - 账户信息
    - 快捷操作按钮

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local theme = require("xiyuan.gui.themes")

-- ============================================================================
-- Folder Definitions / 文件夹定义
-- ============================================================================
local default_folders = {
    {id = "inbox", name = "收件箱", icon = "📥", badge = 0},
    {id = "drafts", name = "草稿箱", icon = "📝", badge = 0},
    {id = "sent", name = "已发送", icon = "📤", badge = 0},
    {id = "starred", name = "星标邮件", icon = "⭐", badge = 0},
    {id = "archive", name = "已归档", icon = "📦", badge = 0},
    {id = "spam", name = "垃圾邮件", icon = "🚫", badge = 0},
    {id = "trash", name = "已删除", icon = "🗑️", badge = 0}
}

-- ============================================================================
-- Sidebar State / 侧边栏状态
-- ============================================================================
local state = {
    folders = default_folders,
    current_folder = "inbox",
    account = {email = "", display_name = "", avatar = ""},
    listeners = {
        folder_selected = {},
        action_clicked = {}
    }
}

-- ============================================================================
-- Folder Management / 文件夹管理
-- ============================================================================
function _M.get_folders() return state.folders end
function _M.get_current_folder() return state.current_folder end

function _M.set_current_folder(folder_id)
    local old_folder = state.current_folder
    state.current_folder = folder_id
    for _, callback in ipairs(state.listeners.folder_selected) do
        callback(folder_id, old_folder)
    end
end

function _M.update_folder_counts(counts)
    for _, folder in ipairs(state.folders) do
        if counts[folder.id] then
            folder.badge = counts[folder.id]
        end
    end
end

function _M.set_account(account)
    state.account = account or {}
end

function _M.get_account()
    return state.account
end

function _M.on_folder_selected(callback)
    table.insert(state.listeners.folder_selected, callback)
end

function _M.on_action(callback)
    table.insert(state.listeners.action_clicked, callback)
end

-- ============================================================================
-- Rendering / 渲染
-- ============================================================================
function _M.render()
    local t = theme.get_current()
    local html = {}

    local avatar = (state.account.avatar or (state.account.email and state.account.email:sub(1, 1)) or "U"):upper()
    local display_name = state.account.display_name or state.account.email or "未登录"
    local email = state.account.email or ""

    local function css(key)
        return t[key] or "#000000"
    end

    -- HTML 结构
    local parts = {
        '<div class="sidebar">',
        '    <div class="sidebar-header">',
        '        <div class="logo">',
        '            <span class="logo-icon">📧</span>',
        '            <span class="logo-text">汐源邮箱</span>',
        '        </div>',
        '    </div>',
        '    <div class="account-section">',
        '        <div class="account-avatar">' .. avatar .. '</div>',
        '        <div class="account-info">',
        '            <div class="account-name">' .. display_name .. '</div>',
        '            <div class="account-email">' .. email .. '</div>',
        '        </div>',
        '    </div>',
        '    <div class="quick-actions">',
        '        <button class="action-btn compose-btn" data-action="compose">✏️ 写信</button>',
        '    </div>',
        '    <nav class="folder-list">'
    }

    for _, part in ipairs(parts) do
        table.insert(html, part)
    end

    -- 文件夹列表
    for _, folder in ipairs(state.folders) do
        local is_active = folder.id == state.current_folder
        local badge = folder.badge > 0 and '<span class="badge">' .. folder.badge .. '</span>' or ''
        local active_class = is_active and ' active' or ''
        table.insert(html, string.format(
            '        <div class="folder-item%s" data-folder="%s"><span class="folder-icon">%s</span><span class="folder-name">%s</span>%s</div>',
            active_class, folder.id, folder.icon, folder.name, badge
        ))
    end

    local footer_parts = {
        '    </nav>',
        '    <div class="sidebar-footer">',
        '        <div class="footer-actions">',
        '            <button class="footer-btn" data-action="settings" title="设置">⚙️</button>',
        '            <button class="footer-btn" data-action="theme" title="切换主题">🌓</button>',
        '            <button class="footer-btn" data-action="logout" title="退出">🚪</button>',
        '        </div>',
        '    </div>',
        '</div>'
    }

    for _, part in ipairs(footer_parts) do
        table.insert(html, part)
    end

    -- CSS 样式
    table.insert(html, string.format([[
<style>
.sidebar {
    width: 240px;
    height: 100vh;
    background: %s;
    border-right: 1px solid %s;
    display: flex;
    flex-direction: column;
}
.sidebar-header {
    padding: 16px;
    border-bottom: 1px solid %s;
}
.logo { display: flex; align-items: center; gap: 8px; }
.logo-icon { font-size: 24px; }
.logo-text { font-size: 18px; font-weight: 600; color: %s; }
.account-section {
    display: flex;
    align-items: center;
    padding: 16px;
    gap: 12px;
    border-bottom: 1px solid %s;
}
.account-avatar {
    width: 40px;
    height: 40px;
    border-radius: 50%;
    background: %s;
    color: white;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
}
.account-name { font-weight: 500; color: %s; }
.account-email { font-size: 12px; color: %s; }
.quick-actions { padding: 12px 16px; }
.action-btn {
    width: 100%%;
    padding: 10px 16px;
    border: none;
    border-radius: 8px;
    background: %s;
    color: %s;
    font-weight: 500;
    cursor: pointer;
}
.action-btn:hover { opacity: 0.9; }
.folder-list { flex: 1; overflow-y: auto; padding: 8px; }
.folder-item {
    display: flex;
    align-items: center;
    padding: 10px 12px;
    border-radius: 8px;
    cursor: pointer;
    gap: 12px;
    color: %s;
}
.folder-item:hover { background: %s; }
.folder-item.active { background: %s; }
.folder-icon { font-size: 18px; width: 24px; text-align: center; }
.folder-name { flex: 1; font-size: 14px; }
.badge {
    background: %s;
    color: white;
    font-size: 11px;
    padding: 2px 6px;
    border-radius: 10px;
}
.sidebar-footer {
    padding: 12px 16px;
    border-top: 1px solid %s;
}
.footer-actions { display: flex; justify-content: space-around; }
.footer-btn {
    width: 36px;
    height: 36px;
    border: none;
    border-radius: 8px;
    background: transparent;
    cursor: pointer;
    font-size: 18px;
}
.footer-btn:hover { background: %s; }
</style>
    ]],
        css("sidebar_bg"),
        css("border"),
        css("border"),
        css("text_primary"),
        css("border"),
        css("accent_primary"),
        css("text_primary"),
        css("text_secondary"),
        css("accent_primary"),
        css("button_primary_text"),
        css("sidebar_text"),
        css("bg_hover"),
        css("sidebar_active"),
        css("accent_danger"),
        css("border"),
        css("bg_hover")
    ))

    return table.concat(html, "\n")
end

return _M
