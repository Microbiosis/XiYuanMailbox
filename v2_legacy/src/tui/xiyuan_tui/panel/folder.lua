---
--- 汐源邮箱 TUI - 文件夹面板
---

local xiyuan_tui_folder_panel = {}
local _M = xiyuan_tui_folder_panel

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_tui_panel = require("tui.xiyuan_tui.panel.panel")
local xiyuan_tui_style = require("tui.xiyuan_tui.style")

-- ============================================
-- 文件夹面板
-- ============================================

local FolderPanel = {}
FolderPanel.__index = FolderPanel
setmetatable(FolderPanel, {__index = xiyuan_tui_panel.create()})

function _M.create(options)
    options = options or {}
    options.type = xiyuan_tui_panel.PANEL_TYPES.FOLDER
    options.title = options.title or "文件夹"

    local self = xiyuan_tui_panel.create(options)

    -- 文件夹数据
    self.folders = options.folders or self:_get_default_folders()
    self.selected_index = options.selected_index or 1

    -- 分隔符位置
    self.divider_y = 8  -- 在哪个位置分隔特殊文件夹和用户文件夹

    -- 图标
    self.icons = {
        inbox = "📥",
        sent = "📤",
        drafts = "📝",
        trash = "🗑️",
        spam = "📨",
        archive = "📦",
        starred = "⭐",
        important = "🏷️",
        folder = "📁",
    }

    -- 回调
    self.on_folder_select = options.on_folder_select

    return self
end

-- ============================================
-- 默认文件夹
-- ============================================

function FolderPanel:_get_default_folders()
    return {
        {id = "inbox", name = "收件箱", icon = self.icons.inbox, count = 0, special = true},
        {id = "sent", name = "已发送", icon = self.icons.sent, count = 0, special = true},
        {id = "drafts", name = "草稿箱", icon = self.icons.drafts, count = 0, special = true},
        {id = "trash", name = "垃圾箱", icon = self.icons.trash, count = 0, special = true},
        {id = "spam", name = "垃圾邮件", icon = self.icons.spam, count = 0, special = true},
        {id = "archive", name = "存档", icon = self.icons.archive, count = 0, special = true},
    }
end

-- ============================================
-- 内容渲染
-- ============================================

function FolderPanel:_draw_content()
    local y = self.y + 1
    local max_y = self.y + self.height - 2

    -- 分隔符
    local divider_shown = false

    for i, folder in ipairs(self.folders) do
        if y > max_y then break end

        -- 分隔符
        if not divider_shown and i == self.divider_y then
            self:_draw_divider(y)
            y = y + 1
            divider_shown = true
        end

        -- 文件夹行
        self:_draw_folder_row(folder, i, y)
        y = y + 1
    end
end

function FolderPanel:_draw_folder_row(folder, index, y)
    local icon = folder.icon or self.icons.folder
    local name = folder.name
    local count = folder.count or 0

    -- 选中效果
    if index == self.selected_index and self._focused then
        self:_draw_box(self.x + 1, y, self.width - 2, 1, xiyuan_tui_style.Attribute.REVERSE)
    end

    -- 名称
    local display_text = string.format("%s %s", icon, name)
    if #display_text > self.width - 10 then
        display_text = display_text:sub(1, self.width - 13) .. "..."
    end
    self:_draw_text(display_text, self.x + 2, y, self.width - 8)

    -- 未读数
    if count > 0 then
        local count_text = tostring(count)
        if count > 999 then
            count_text = "999+"
        end
        self:_draw_text(count_text, self.x + self.width - #count_text - 2, y, #count_text)
    end
end

function FolderPanel:_draw_divider(y)
    local divider = "─"
    self:_draw_text(divider:rep(self.width - 2), self.x + 1, y, self.width - 2)
end

-- ============================================
-- 输入处理
-- ============================================

function FolderPanel:_on_input(ch, key)
    if key == "up" or key == "k" then
        if self.selected_index > 1 then
            self.selected_index = self.selected_index - 1
            self:_trigger_select()
        end
        return true
    elseif key == "down" or key == "j" then
        if self.selected_index < #self.folders then
            self.selected_index = self.selected_index + 1
            self:_trigger_select()
        end
        return true
    elseif key == "enter" or key == " " then
        self:_trigger_select()
        return true
    elseif key == "home" then
        self.selected_index = 1
        self:_trigger_select()
        return true
    elseif key == "end" then
        self.selected_index = #self.folders
        self:_trigger_select()
        return true
    end

    return false
end

function FolderPanel:_trigger_select()
    local folder = self.folders[self.selected_index]
    if folder and self.on_folder_select then
        self.on_folder_select(folder, self.selected_index)
    end
    self._event.emit("folder:select", {folder = folder, panel = self})
end

-- ============================================
-- 方法
-- ============================================

function FolderPanel:set_folders(folders)
    self.folders = folders or {}
    self.selected_index = math.min(self.selected_index, #self.folders)
end

function FolderPanel:get_selected_folder()
    return self.folders[self.selected_index]
end

function FolderPanel:select_folder(folder_id)
    for i, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            self.selected_index = i
            self:_trigger_select()
            return true
        end
    end
    return false
end

function FolderPanel:update_folder_count(folder_id, count)
    for _, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            folder.count = count
            return true
        end
    end
    return false
end

function FolderPanel:add_folder(folder)
    table.insert(self.folders, folder)
end

function FolderPanel:remove_folder(folder_id)
    for i, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            table.remove(self.folders, i)
            if self.selected_index > #self.folders then
                self.selected_index = #self.folders
            end
            return true
        end
    end
    return false
end

return _M
