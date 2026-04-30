--[[
  xiyuan_widget/folderlist.lua - GUI 文件夹列表组件

  提供邮件文件夹侧边栏 UI 组件

  功能：
  - 文件夹列表展示（收件箱、已发送、草稿箱等）
  - 未读邮件数量显示
  - 文件夹层级支持
  - 快捷文件夹（星标、重要）
  - 拖拽排序支持
  - 事件回调

  Author: XiYuan Mail Team
  Version: 2.0.0
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local List = require("src.ui.xiyuan_widget.list")

local FolderList = setmetatable({}, { __index = Widget })
FolderList.__index = FolderList

-- 文件夹类型
FolderList.FOLDER_TYPE = {
    SYSTEM = "system",       -- 系统文件夹
    INBOX = "inbox",         -- 收件箱
    SENT = "sent",           -- 已发送
    DRAFTS = "drafts",       -- 草稿箱
    TRASH = "trash",         -- 垃圾箱
    SPAM = "spam",           -- 垃圾邮件
    ARCHIVE = "archive",     -- 存档
    STARRED = "starred",     -- 星标邮件
    IMPORTANT = "important",  -- 重要邮件
    CUSTOM = "custom",        -- 自定义文件夹
}

-- 创建 FolderList 实例
function FolderList.new(options)
    local self = setmetatable(Widget.new(options), FolderList)

    options = options or {}

    -- 文件夹数据
    self.folders = options.folders or self:_get_default_folders()
    self.selected_id = options.selected_id or "inbox"

    -- 分隔位置（系统文件夹和自定义文件夹之间）
    self.divider_index = 7  -- 收件箱、已发送、草稿箱、垃圾箱、垃圾邮件、存档、星标 = 7

    -- 图标配置
    self.icons = {
        inbox = "📥",
        sent = "📤",
        drafts = "📝",
        trash = "🗑️",
        spam = "🚫",
        archive = "📦",
        starred = "⭐",
        important = "🏷️",
        folder = "📁",
        folder_open = "📂",
    }

    -- 显示选项
    self.show_counts = options.show_counts ~= false
    self.show_icons = options.show_icons ~= false
    self.compact_mode = options.compact_mode or false

    -- 颜色配置
    self.colors = {
        background = options.background or "#f8f9fa",
        foreground = options.foreground or "#202124",
        selected_background = options.selected_background or "#e8f0fe",
        selected_foreground = options.selected_foreground or "#1a73e8",
        hover_background = options.hover_background or "#f1f3f4",
        unread_color = options.unread_color or "#d93025",
        divider_color = options.divider_color or "#dadce0",
        system_folder_color = options.system_folder_color or "#5f6368",
        custom_folder_color = options.custom_folder_color or "#202124",
    }

    -- 行高
    self.row_height = self.compact_mode and 32 or 40

    -- 回调
    self.on_folder_select = options.on_folder_select

    -- 可聚焦
    self.focusable = true
    self._focused = false

    -- 注册事件
    if self.on_folder_select then
        self:on("folder_select", self.on_folder_select)
    end

    return self
end

-- 默认图标
FolderList.DEFAULT_ICONS = {
    inbox = "📥",
    sent = "📤",
    drafts = "📝",
    trash = "🗑️",
    spam = "🚫",
    archive = "📦",
    starred = "⭐",
    important = "🏷️",
    folder = "📁",
    folder_open = "📂",
}

-- 获取默认文件夹
function FolderList:_get_default_folders()
    local icons = FolderList.DEFAULT_ICONS
    return {
        {
            id = "inbox",
            name = "收件箱",
            type = FolderList.FOLDER_TYPE.INBOX,
            icon = icons.inbox,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "starred",
            name = "星标邮件",
            type = FolderList.FOLDER_TYPE.STARRED,
            icon = icons.starred,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "important",
            name = "重要邮件",
            type = FolderList.FOLDER_TYPE.IMPORTANT,
            icon = icons.important,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "sent",
            name = "已发送",
            type = FolderList.FOLDER_TYPE.SENT,
            icon = icons.sent,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "drafts",
            name = "草稿箱",
            type = FolderList.FOLDER_TYPE.DRAFTS,
            icon = icons.drafts,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "archive",
            name = "存档",
            type = FolderList.FOLDER_TYPE.ARCHIVE,
            icon = icons.archive,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "spam",
            name = "垃圾邮件",
            type = FolderList.FOLDER_TYPE.SPAM,
            icon = icons.spam,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
        {
            id = "trash",
            name = "垃圾箱",
            type = FolderList.FOLDER_TYPE.TRASH,
            icon = icons.trash,
            unread_count = 0,
            total_count = 0,
            special = true,
        },
    }
end

-- 获取选中的文件夹
function FolderList:get_selected_folder()
    for _, folder in ipairs(self.folders) do
        if folder.id == self.selected_id then
            return folder
        end
    end
    return nil
end

-- 获取选中文件夹 ID
function FolderList:get_selected_id()
    return self.selected_id
end

-- 设置选中文件夹
function FolderList:set_selected_id(folder_id)
    local found = false
    for _, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            found = true
            break
        end
    end

    if found then
        self.selected_id = folder_id
        self:emit("folder_select", folder_id)
        self:invalidate()
    end
end

-- 设置文件夹列表
function FolderList:set_folders(folders)
    self.folders = folders or {}
    self:invalidate()
end

-- 更新文件夹计数
function FolderList:update_counts(counts)
    for _, folder in ipairs(self.folders) do
        if counts[folder.id] then
            folder.unread_count = counts[folder.id].unread or 0
            folder.total_count = counts[folder.id].total or 0
        end
    end
    self:invalidate()
end

-- 更新单个文件夹计数
function FolderList:update_folder_count(folder_id, unread, total)
    for _, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            folder.unread_count = unread or folder.unread_count
            folder.total_count = total or folder.total_count
            self:invalidate()
            return true
        end
    end
    return false
end

-- 获取文件夹
function FolderList:get_folder_by_id(folder_id)
    for _, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            return folder
        end
    end
    return nil
end

-- 获取总未读数
function FolderList:get_total_unread_count()
    local total = 0
    for _, folder in ipairs(self.folders) do
        if folder.type ~= FolderList.FOLDER_TYPE.TRASH and folder.type ~= FolderList.FOLDER_TYPE.SPAM then
            total = total + (folder.unread_count or 0)
        end
    end
    return total
end

-- 获取系统文件夹
function FolderList:get_system_folders()
    local result = {}
    for _, folder in ipairs(self.folders) do
        if folder.special then
            table.insert(result, folder)
        end
    end
    return result
end

-- 获取自定义文件夹
function FolderList:get_custom_folders()
    local result = {}
    for _, folder in ipairs(self.folders) do
        if not folder.special then
            table.insert(result, folder)
        end
    end
    return result
end

-- 添加自定义文件夹
function FolderList:add_folder(folder)
    folder.special = false
    table.insert(self.folders, folder)
    self:invalidate()
end

-- 移除文件夹
function FolderList:remove_folder(folder_id)
    for i, folder in ipairs(self.folders) do
        if folder.id == folder_id and not folder.special then
            table.remove(self.folders, i)
            if self.selected_id == folder_id then
                self.selected_id = "inbox"
            end
            self:invalidate()
            return true
        end
    end
    return false
end

-- 重命名文件夹
function FolderList:rename_folder(folder_id, new_name)
    for _, folder in ipairs(self.folders) do
        if folder.id == folder_id and not folder.special then
            folder.name = new_name
            self:invalidate()
            return true
        end
    end
    return false
end

-- 按 ID 查找文件夹索引
function FolderList:_find_index_by_id(folder_id)
    for i, folder in ipairs(self.folders) do
        if folder.id == folder_id then
            return i
        end
    end
    return nil
end

-- 键盘事件处理
function FolderList:handle_key(key)
    if not self._focused then return false end

    local current_index = self:_find_index_by_id(self.selected_id)
    if not current_index then return false end

    if key == "up" or key == "k" then
        -- 上移
        if current_index > 1 then
            self:set_selected_id(self.folders[current_index - 1].id)
        end
        return true
    elseif key == "down" or key == "j" then
        -- 下移
        if current_index < #self.folders then
            self:set_selected_id(self.folders[current_index + 1].id)
        end
        return true
    elseif key == "home" then
        -- 首页
        if #self.folders > 0 then
            self:set_selected_id(self.folders[1].id)
        end
        return true
    elseif key == "end" then
        -- 末页
        if #self.folders > 0 then
            self:set_selected_id(self.folders[#self.folders].id)
        end
        return true
    elseif key == "enter" then
        -- 回车确认
        local folder = self:get_selected_folder()
        if folder then
            self:emit("folder_select", folder.id)
        end
        return true
    end

    return false
end

-- 获取首选尺寸
function FolderList:get_preferred_size()
    local height = #self.folders * self.row_height
    return {
        width = self.compact_mode and 180 or 220,
        height = math.max(200, math.min(height + 40, 600))
    }
end

-- 导出
return FolderList
