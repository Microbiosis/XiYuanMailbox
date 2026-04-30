---
--- 汐源邮箱 TUI - 文件夹列表组件
---
--- 将 GUI folderlist 组件适配到终端渲染

local xiyuan_tui_folderlist = {}
local _M = xiyuan_tui_folderlist

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TUI FolderList"

-- ============================================
-- ANSI 属性常量
-- ============================================

local ATTR = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    UNDERLINE = 4,
    REVERSE = 7,
}

-- ============================================
-- 特殊文件夹常量
-- ============================================

_M.SPECIAL_ICONS = {
    inbox = "📥",
    drafts = "📝",
    sent = "📤",
    trash = "🗑",
    junk = "🚫",
    archive = "📦",
    starred = "⭐",
    important = "🔴",
    all_mail = "📬",
}

_M.SPECIAL_NAMES = {
    inbox = "收件箱",
    drafts = "草稿箱",
    sent = "已发送",
    trash = "垃圾箱",
    junk = "垃圾邮件",
    archive = "归档",
    starred = "星标邮件",
    important = "重要邮件",
    all_mail = "所有邮件",
}

-- ============================================
-- 文件夹列表组件
-- ============================================

local FolderList = {}
FolderList.__index = FolderList

--- 创建 FolderList 实例
function _M.create(options)
    options = options or {}

    local self = setmetatable({}, FolderList)

    -- 文件夹数据
    self.folders = {}
    self.folder_tree = {}

    -- 选中的文件夹
    self.selected_folder = nil
    self.selected_index = 1

    -- 显示选项
    self.show_icons = options.show_icons ~= false
    self.show_counts = options.show_counts ~= false
    self.compact_mode = options.compact_mode or false

    -- TUI 样式
    self.style = {
        normal = ATTR.NORMAL,
        selected = ATTR.REVERSE,
        unread = ATTR.BOLD,
        folder = ATTR.NORMAL,
        special = ATTR.BOLD,
        count = ATTR.DIM,
        collapsed = ATTR.DIM,
        expanded = ATTR.BOLD,
    }

    -- 尺寸
    self.content_width = 20
    self.content_height = 20

    -- 回调
    self.on_folder_select = options.on_folder_select
    self.on_folder_activate = options.on_folder_activate
    self.on_folder_context = options.on_folder_context

    -- 展开状态
    self.expanded_folders = {}

    return self
end

--- 获取文件夹图标
function FolderList:_get_folder_icon(folder)
    if self.show_icons then
        local special = folder.special_use or folder.special
        if special and _M.SPECIAL_ICONS[special] then
            return _M.SPECIAL_ICONS[special]
        end
        return "📁"  -- 普通文件夹
    end
    return ""
end

--- 获取文件夹显示名称
function FolderList:_get_folder_name(folder)
    local special = folder.special_use or folder.special
    if special and _M.SPECIAL_NAMES[special] then
        return _M.SPECIAL_NAMES[special]
    end
    return folder.name or folder.display_name or "未知"
end

--- 格式化计数
function FolderList:_format_count(count)
    if not count or count == 0 then
        return ""
    elseif count > 999 then
        return "999+"
    else
        return tostring(count)
    end
end

--- 截断文本
function FolderList:_truncate(text, max_len)
    if not text then return "" end
    text = tostring(text)
    if max_len and #text > max_len then
        return text:sub(1, max_len - 1) .. "…"
    end
    return text
end

--- 构建文件夹树
function FolderList:_build_tree(folders)
    local tree = {}
    local folder_map = {}

    -- 创建文件夹映射
    for _, folder in ipairs(folders) do
        folder_map[folder.id or folder.path] = folder
        folder.children = {}
        folder.depth = 0
    end

    -- 构建树结构
    for _, folder in ipairs(folders) do
        if folder.parent_id and folder_map[folder.parent_id] then
            folder.depth = folder_map[folder.parent_id].depth + 1
            table.insert(folder_map[folder.parent_id].children, folder)
        else
            table.insert(tree, folder)
        end
    end

    return tree
end

--- 扁平化文件夹树（用于渲染）
function FolderList:_flatten_tree(tree, result)
    result = result or {}

    for _, folder in ipairs(tree) do
        table.insert(result, folder)

        if self.expanded_folders[folder.id or folder.path] and folder.children and #folder.children > 0 then
            self:_flatten_tree(folder.children, result)
        end
    end

    return result
end

--- 渲染文件夹项
function FolderList:_render_folder(folder, is_selected)
    local width = self.content_width or 20
    local indent = (folder.depth or 0) * 2
    local x = indent

    local parts = {}

    -- 展开/折叠指示器
    if folder.children and #folder.children > 0 then
        if self.expanded_folders[folder.id or folder.path] then
            table.insert(parts, "▼")
        else
            table.insert(parts, "▶")
        end
    else
        table.insert(parts, " ")
    end
    x = x + 1

    -- 图标
    local icon = self:_get_folder_icon(folder)
    if icon ~= "" then
        table.insert(parts, icon)
    end
    x = x + 1

    -- 名称
    local name = self:_get_folder_name(folder)
    local name_width = width - x - 1
    if self.show_counts then
        name_width = name_width - 5
    end
    table.insert(parts, self:_truncate(name, name_width))

    -- 计数
    if self.show_counts then
        local count_str = self:_format_count(folder.unread)
        if count_str ~= "" then
            local spaces = width - x - #name - #count_str - 1
            if spaces > 0 then
                table.insert(parts, string.rep(" ", spaces))
            end
            table.insert(parts, count_str)
        end
    end

    return table.concat(parts, "")
end

--- 渲染文件夹列表（返回字符串数组）
function FolderList:render()
    local lines = {}

    if not self.folders or #self.folders == 0 then
        return {"(无文件夹)"}
    end

    -- 构建并扁平化树
    self.folder_tree = self:_build_tree(self.folders)
    local flat_folders = self:_flatten_tree(self.folder_tree)

    -- 渲染每个文件夹
    for i, folder in ipairs(flat_folders) do
        local is_selected = self.selected_folder and
            (self.selected_folder.id == folder.id or self.selected_folder.path == folder.path)
        table.insert(lines, self:_render_folder(folder, is_selected))
    end

    return lines
end

--- 设置文件夹数据
function FolderList:set_folders(folders)
    self.folders = folders or {}
    self.selected_folder = self.folders[1] or nil
    self.selected_index = 1
    self.expanded_folders = {}
end

--- 设置选中的文件夹
function FolderList:set_selected(folder)
    self.selected_folder = folder

    -- 找到索引
    for i, f in ipairs(self.folders) do
        if f.id == folder.id or f.path == folder.path then
            self.selected_index = i
            break
        end
    end

    if self.on_folder_select then
        self.on_folder_select(folder)
    end
end

--- 获取选中的文件夹
function FolderList:get_selected()
    return self.selected_folder
end

--- 切换文件夹展开状态
function FolderList:toggle_expand(index)
    local flat_folders = self:_flatten_tree(self.folder_tree)
    local folder = flat_folders[index]

    if folder and folder.children and #folder.children > 0 then
        local key = folder.id or folder.path
        self.expanded_folders[key] = not self.expanded_folders[key]
    end
end

--- 展开所有文件夹
function FolderList:expand_all()
    for _, folder in ipairs(self.folders) do
        if folder.children and #folder.children > 0 then
            self.expanded_folders[folder.id or folder.path] = true
        end
    end
end

--- 折叠所有文件夹
function FolderList:collapse_all()
    self.expanded_folders = {}
end

--- 获取文件夹计数统计
function FolderList:get_counts()
    local counts = {
        total = 0,
        unread = 0,
        starred = 0,
    }

    for _, folder in ipairs(self.folders) do
        counts.total = counts.total + 1
        counts.unread = counts.unread + (folder.unread or 0)
        counts.starred = counts.starred + (folder.starred or 0)
    end

    return counts
end

--- 按类型获取文件夹
function FolderList:get_folders_by_type(special_use)
    local result = {}
    for _, folder in ipairs(self.folders) do
        if folder.special_use == special_use or folder.special == special_use then
            table.insert(result, folder)
        end
    end
    return result
end

--- 获取特殊文件夹
function FolderList:get_special_folder(special_use)
    return self:get_folders_by_type(special_use)[1]
end

return _M
