--[[
  xiyuan_desktop/shortcut/shortcut_registry.lua - 快捷键注册表

  提供快捷键的持久化存储、导入导出、冲突检测等
]]

local ShortcutRegistry = {}
ShortcutRegistry.__index = ShortcutRegistry

-- 内置快捷键分类
local CATEGORIES = {
    COMPOSE = "compose",       -- 撰写相关
    MAIL = "mail",             -- 邮件操作
    FOLDER = "folder",         -- 文件夹操作
    NAVIGATION = "navigation", -- 导航
    EDIT = "edit",             -- 编辑
    FILE = "file",             -- 文件操作
    VIEW = "view",             -- 视图
    SEARCH = "search",         -- 搜索
    TOOL = "tool",             -- 工具
    HELP = "help",            -- 帮助
    WINDOW = "window",         -- 窗口管理
}

-- 创建快捷键注册表
function ShortcutRegistry.new(config)
    local self = setmetatable({}, ShortcutRegistry)

    self.registry = {}  -- keyseq -> binding
    self.by_action = {} -- action -> keyseq
    self.by_category = {} -- category -> { keyseq -> binding }
    self.conflicts = {}  -- 冲突记录

    -- 配置
    self.enable_conflict_check = config.enable_conflict_check ~= false
    self.defaults = config.defaults or {}

    -- 加载默认快捷键
    self:_load_defaults()

    return self
end

-- 加载默认快捷键
function ShortcutRegistry:_load_defaults()
    -- 邮件撰写
    self:register_default("compose", {
        { keyseq = "Ctrl+N", action = "compose", label = "撰写新邮件" },
        { keyseq = "Ctrl+Shift+E", action = "insert_template", label = "插入模板" },
    })

    -- 邮件操作
    self:register_default("mail", {
        { keyseq = "Ctrl+R", action = "reply", label = "回复" },
        { keyseq = "Ctrl+Shift+R", action = "reply_all", label = "全部回复" },
        { keyseq = "Ctrl+F", action = "forward", label = "转发" },
        { keyseq = "Ctrl+E", action = "archive", label = "归档" },
        { keyseq = "Delete", action = "delete", label = "删除" },
        { keyseq = "Shift+Delete", action = "permanent_delete", label = "永久删除" },
        { keyseq = "E", action = "archive", label = "归档" },
        { keyseq = "!", action = "mark_spam", label = "标记垃圾邮件" },
        { keyseq = "U", action = "mark_unread", label = "标记未读" },
        { keyseq = "I", action = "mark_important", label = "标记重要" },
        { keyseq = "Star", action = "toggle_star", label = "切换星标" },
        { keyseq = "]", action = "label", label = "添加标签" },
        { keyseq = "[", action = "remove_label", label = "移除标签" },
    })

    -- 导航
    self:register_default("navigation", {
        { keyseq = "J", action = "next_message", label = "下一封" },
        { keyseq = "K", action = "prev_message", label = "上一封" },
        { keyseq = "O", action = "open_message", label = "打开邮件" },
        { keyseq = "Enter", action = "open_message", label = "打开邮件" },
        { keyseq = "G", action = "goto_inbox", label = "转到收件箱" },
        { keyseq = "Ctrl+G", action = "goto_sent", label = "转到已发送" },
        { keyseq = "G+D", action = "goto_draft", label = "转到草稿" },
        { keyseq = "G+A", action = "goto_archive", label = "转到归档" },
        { keyseq = "G+S", action = "goto_starred", label = "转到星标邮件" },
        { keyseq = "G+C", action = "goto_contacts", label = "转到联系人" },
    })

    -- 搜索
    self:register_default("search", {
        { keyseq = "/", action = "search", label = "搜索" },
        { keyseq = "Ctrl+G", action = "search_again", label = "再次搜索" },
        { keyseq = "Ctrl+Shift+G", action = "search_again", label = "反向搜索" },
        { keyseq = "Ctrl+/", action = "search_help", label = "搜索帮助" },
    })

    -- 编辑
    self:register_default("edit", {
        { keyseq = "Ctrl+Z", action = "undo", label = "撤销" },
        { keyseq = "Ctrl+Y", action = "redo", label = "重做" },
        { keyseq = "Ctrl+X", action = "cut", label = "剪切" },
        { keyseq = "Ctrl+C", action = "copy", label = "复制" },
        { keyseq = "Ctrl+V", action = "paste", label = "粘贴" },
        { keyseq = "Ctrl+Shift+V", action = "paste_plain", label = "粘贴纯文本" },
        { keyseq = "Ctrl+A", action = "select_all", label = "全选" },
        { keyseq = "Ctrl+K", action = "insert_link", label = "插入链接" },
        { keyseq = "Ctrl+B", action = "bold", label = "粗体" },
        { keyseq = "Ctrl+I", action = "italic", label = "斜体" },
        { keyseq = "Ctrl+U", action = "underline", label = "下划线" },
    })

    -- 文件
    self:register_default("file", {
        { keyseq = "Ctrl+S", action = "save", label = "保存" },
        { keyseq = "Ctrl+Shift+S", action = "save_all", label = "保存全部" },
        { keyseq = "Ctrl+O", action = "open", label = "打开" },
        { keyseq = "Ctrl+W", action = "close", label = "关闭" },
        { keyseq = "Ctrl+Q", action = "quit", label = "退出" },
        { keyseq = "Ctrl+P", action = "print", label = "打印" },
    })

    -- 视图
    self:register_default("view", {
        { keyseq = "V", action = "view_source", label = "查看原文" },
        { keyseq = "P", action = "view_printed", label = "打印预览" },
        { keyseq = "Ctrl+.", action = "zoom_in", label = "放大" },
        { keyseq = "Ctrl+-", action = "zoom_out", label = "缩小" },
        { keyseq = "Ctrl+0", action = "zoom_reset", label = "重置缩放" },
    })

    -- 工具
    self:register_default("tool", {
        { keyseq = "Ctrl+,", action = "settings", label = "设置" },
        { keyseq = "Ctrl+Shift+N", action = "new_window", label = "新窗口" },
        { keyseq = "Ctrl+T", action = "new_tab", label = "新标签页" },
        { keyseq = "Ctrl+Shift+T", action = "reopen_tab", label = "重新打开标签" },
        { keyseq = "Ctrl+W", action = "close_tab", label = "关闭标签" },
        { keyseq = "Ctrl+Tab", action = "next_tab", label = "下一个标签" },
        { keyseq = "Ctrl+Shift+Tab", action = "prev_tab", label = "上一个标签" },
        { keyseq = "Ctrl+1", action = "goto_tab_1", label = "转到标签 1" },
        { keyseq = "Ctrl+2", action = "goto_tab_2", label = "转到标签 2" },
        { keyseq = "Ctrl+3", action = "goto_tab_3", label = "转到标签 3" },
        { keyseq = "Ctrl+4", action = "goto_tab_4", label = "转到标签 4" },
        { keyseq = "Ctrl+5", action = "goto_tab_5", label = "转到标签 5" },
        { keyseq = "Ctrl+9", action = "goto_last_tab", label = "转到最后标签" },
    })

    -- 帮助
    self:register_default("help", {
        { keyseq = "F1", action = "help", label = "帮助" },
        { keyseq = "?", action = "show_shortcuts", label = "显示快捷键" },
    })
end

-- 注册默认分类
function ShortcutRegistry:register_default(category, shortcuts)
    if not self.by_category[category] then
        self.by_category[category] = {}
    end

    for _, shortcut in ipairs(shortcuts) do
        shortcut.category = category
        self:_register(shortcut)
        table.insert(self.by_category[category], shortcut)
    end
end

-- 注册快捷键
function ShortcutRegistry:register(config)
    -- 冲突检测
    if self.enable_conflict_check then
        local conflict = self:_check_conflict(config.keyseq)
        if conflict and conflict.action ~= config.action then
            self.conflicts[config.keyseq] = conflict
            return false, "快捷键冲突: " .. config.keyseq .. " 已被 " .. conflict.label .. " 使用"
        end
    end

    self:_register(config)
    return true
end

-- 内部注册
function ShortcutRegistry:_register(config)
    self.registry[config.keyseq] = config
    self.by_action[config.action] = config.keyseq
end

-- 注销快捷键
function ShortcutRegistry:unregister(keyseq)
    local config = self.registry[keyseq]
    if config then
        self.by_action[config.action] = nil
        self.registry[keyseq] = nil
        return true
    end
    return false
end

-- 检查冲突
function ShortcutRegistry:_check_conflict(keyseq)
    return self.registry[keyseq]
end

-- 获取快捷键
function ShortcutRegistry:get(keyseq)
    return self.registry[keyseq]
end

-- 获取动作快捷键
function ShortcutRegistry:get_by_action(action)
    local keyseq = self.by_action[action]
    if keyseq then
        return self.registry[keyseq]
    end
    return nil
end

-- 获取分类快捷键
function ShortcutRegistry:get_by_category(category)
    return self.by_category[category] or {}
end

-- 获取所有快捷键
function ShortcutRegistry:get_all()
    return self.registry
end

-- 获取冲突列表
function ShortcutRegistry:get_conflicts()
    return self.conflicts
end

-- 清除冲突记录
function ShortcutRegistry:clear_conflicts()
    self.conflicts = {}
end

-- 导出配置
function ShortcutRegistry:export()
    local result = {}
    for keyseq, config in pairs(self.registry) do
        result[keyseq] = {
            action = config.action,
            label = config.label,
            category = config.category,
        }
    end
    return result
end

-- 导入配置
function ShortcutRegistry:import(config)
    local conflicts = {}
    local imported = 0

    for keyseq, shortcut_config in pairs(config) do
        local success, err = self:register({
            keyseq = keyseq,
            action = shortcut_config.action,
            label = shortcut_config.label,
            category = shortcut_config.category,
        })

        if success then
            imported = imported + 1
        else
            table.insert(conflicts, { keyseq = keyseq, error = err })
        end
    end

    return imported, conflicts
end

-- 重置为默认
function ShortcutRegistry:reset()
    self.registry = {}
    self.by_action = {}
    self.by_category = {}
    self.conflicts = {}
    self:_load_defaults()
end

-- 重置分类
function ShortcutRegistry:reset_category(category)
    local shortcuts = self.by_category[category]
    if shortcuts then
        for _, shortcut in ipairs(shortcuts) do
            self:unregister(shortcut.keyseq)
        end
    end

    -- 重新加载默认
    self:register_default(category, self.defaults[category] or {})
end

-- 搜索快捷键
function ShortcutRegistry:search(query)
    local result = {}
    query = query:lower()

    for keyseq, config in pairs(self.registry) do
        if config.label:lower():find(query) or
           config.action:lower():find(query) or
           keyseq:lower():find(query) then
            result[keyseq] = config
        end
    end

    return result
end

-- 获取冲突报告
function ShortcutRegistry:get_conflict_report()
    local report = {}
    for keyseq, conflict in pairs(self.conflicts) do
        table.insert(report, {
            keyseq = keyseq,
            action = conflict.action,
            label = conflict.label,
        })
    end
    return report
end

ShortcutRegistry.CATEGORY = CATEGORIES

return ShortcutRegistry
