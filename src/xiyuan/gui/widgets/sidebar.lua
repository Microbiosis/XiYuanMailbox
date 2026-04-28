--[[
    XiYuan Mail - Sidebar Widget
    汐源邮箱 - 侧边栏组件

    ProtonMail-style sidebar navigation.
    ProtonMail 风格的侧边栏导航组件。

    Features:
    - Folder navigation (Inbox, Drafts, Sent, etc.)
    - Account information display
    - Quick action buttons
    - Badge counters for unread emails
    - Event listeners for interactions

    Author: XiYuan Mail Team / 汐源邮箱团队
    Version: 1.0
]]
local _M = {}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local theme = require("xiyuan.gui.themes")  -- Theme module / 主题模块

-- ============================================================================
-- Folder Definitions / 文件夹定义
-- ============================================================================
local default_folders = {
    {id = "inbox", name = "收件箱 / Inbox", name_en = "Inbox", icon = "📥", badge = 0},
    {id = "drafts", name = "草稿箱 / Drafts", name_en = "Drafts", icon = "📝", badge = 0},
    {id = "sent", name = "已发送 / Sent", name_en = "Sent", icon = "📤", badge = 0},
    {id = "starred", name = "星标邮件 / Starred", name_en = "Starred", icon = "⭐", badge = 0},
    {id = "archive", name = "已归档 / Archive", name_en = "Archive", icon = "📦", badge = 0},
    {id = "spam", name = "垃圾邮件 / Spam", name_en = "Spam", icon = "🚫", badge = 0},
    {id = "trash", name = "已删除 / Trash", name_en = "Trash", icon = "🗑️", badge = 0}
}

-- ============================================================================
-- Sidebar State / 侧边栏状态
-- ============================================================================
local state = {
    folders = default_folders,         -- Folder list / 文件夹列表
    current_folder = "inbox",          -- Current active folder / 当前激活的文件夹
    account = {                        -- Account info / 账户信息
        email = "",
        display_name = "",
        avatar = ""
    },
    listeners = {                       -- Event listeners / 事件监听器
        folder_selected = {},           -- Folder selection callback / 文件夹选择回调
        action_clicked = {}             -- Action click callback / 操作点击回调
    }
}

-- ============================================================================
-- Folder Management / 文件夹管理
-- ============================================================================

--- Get all folders / 获取所有文件夹
--- @return table Folder list / 文件夹列表
function _M.get_folders()
    return state.folders
end

--- Get current folder / 获取当前文件夹
--- @return string Current folder ID / 当前文件夹 ID
function _M.get_current_folder()
    return state.current_folder
end

--- Set current folder / 设置当前文件夹
--- @param folder_id string Folder ID / 文件夹 ID
function _M.set_current_folder(folder_id)
    local old_folder = state.current_folder
    state.current_folder = folder_id
    -- Notify listeners / 通知监听器
    for _, callback in ipairs(state.listeners.folder_selected) do
        callback(folder_id, old_folder)
    end
end

--- Update folder counts / 更新文件夹计数
--- @param counts table Folder counts {folder_id = count} / 文件夹计数
function _M.update_folder_counts(counts)
    for _, folder in ipairs(state.folders) do
        if counts[folder.id] then
            folder.badge = counts[folder.id]
        end
    end
end

-- ============================================================================
-- Account Management / 账户管理
-- ============================================================================

--- Set account info / 设置账户信息
--- @param account table Account data / 账户数据
function _M.set_account(account)
    state.account = account or {}
end

--- Get account info / 获取账户信息
--- @return table Account data / 账户数据
function _M.get_account()
    return state.account
end

-- ============================================================================
-- Event Listeners / 事件监听
-- ============================================================================

--- Register folder selection callback / 注册文件夹选择回调
--- @param callback function Callback function / 回调函数
function _M.on_folder_selected(callback)
    table.insert(state.listeners.folder_selected, callback)
end

--- Register action click callback / 注册操作点击回调
--- @param callback function Callback function / 回调函数
function _M.on_action(callback)
    table.insert(state.listeners.action_clicked, callback)
end

-- ============================================================================
-- Rendering / 渲染
-- ============================================================================

--- Render sidebar HTML / 渲染侧边栏 HTML
--- @param lang string Language code ("zh" or "en") / 语言代码
--- @return string HTML content / HTML 内容
function _M.render(lang)
    lang = lang or "zh"
    local html = {}

    -- Sidebar container / 侧边栏容器
    table.insert(html, '<div class="sidebar">')

    -- Header / 头部
    table.insert(html, '    <div class="sidebar-header">')
    table.insert(html, '        <span class="logo">✉️</span>')
    table.insert(html, '        <span class="title">' .. (lang == "zh" and "汐源邮箱" or "XiYuan Mail") .. '</span>')
    table.insert(html, '    </div>')

    -- Folder list / 文件夹列表
    table.insert(html, '    <div class="folder-list">')
    for _, folder in ipairs(state.folders) do
        local active = (folder.id == state.current_folder) and " active" or ""
        local badge = folder.badge > 0 and ('<span class="badge">' .. folder.badge .. '</span>') or ""

        table.insert(html, string.format(
            '        <div class="folder-item%s" data-folder="%s">',
            active, folder.id
        ))
        table.insert(html, string.format(
            '            <span class="folder-icon">%s</span>',
            folder.icon
        ))
        table.insert(html, string.format(
            '            <span class="folder-name">%s</span>',
            lang == "zh" and folder.name or folder.name_en
        ))
        table.insert(html, '            ' .. badge)
        table.insert(html, '        </div>')
    end
    table.insert(html, '    </div>')

    -- Action buttons / 操作按钮
    table.insert(html, '    <div class="sidebar-actions">')
    table.insert(html, string.format(
        '        <button class="action-btn compose" data-action="compose">✏️ %s</button>',
        lang == "zh" and "写邮件" or "Compose"
    ))
    table.insert(html, string.format(
        '        <button class="action-btn settings" data-action="settings">⚙️ %s</button>',
        lang == "zh" and "设置" or "Settings"
    ))
    table.insert(html, '    </div>')

    -- Account section / 账户区域
    table.insert(html, '    <div class="sidebar-account">')
    table.insert(html, string.format(
        '        <span class="account-avatar">%s</span>',
        state.account.avatar or "👤"
    ))
    table.insert(html, string.format(
        '        <span class="account-email">%s</span>',
        state.account.email or (lang == "zh" and "未登录" or "Not logged in")
    ))
    table.insert(html, '    </div>')

    table.insert(html, '</div>')

    return table.concat(html, "\n")
end

return _M
