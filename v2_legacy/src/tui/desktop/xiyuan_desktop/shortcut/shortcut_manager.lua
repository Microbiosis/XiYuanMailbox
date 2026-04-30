--[[
  xiyuan_desktop/shortcut/shortcut_manager.lua - 快捷键管理器

  管理全局快捷键、上下文快捷键、冲突检测等
]]

local ShortcutManager = {}
ShortcutManager.__index = ShortcutManager

-- 快捷键模式
local SHORTCUT_MODE = {
    GLOBAL = "global",         -- 全局快捷键
    CONTEXT = "context",       -- 上下文快捷键
    TEXT_INPUT = "text_input", -- 文本输入模式快捷键
}

-- 创建快捷键管理器
function ShortcutManager.new(config)
    local self = setmetatable({}, ShortcutManager)

    self.shortcuts = {}         -- 快捷键映射表
    self.contexts = {}          -- 上下文快捷键
    self.current_context = nil  -- 当前上下文
    self.enabled = true
    self.on_conflict = config.on_conflict    -- 冲突检测回调
    self.on_execute = config.on_execute      -- 执行回调

    -- 内置模式
    self.modes = {
        global = ShortcutManager.new_context(),
        text_input = ShortcutManager.new_context(),
    }

    -- 预设快捷键
    self:_init_presets()

    return self
end

-- 创建新上下文
function ShortcutManager.new_context()
    return {
        shortcuts = {},     -- key -> action
        keyseq_map = {},    -- 按键序列 -> action
        conflict_map = {},  -- 检测冲突
    }
end

-- 初始化预设快捷键
function ShortcutManager:_init_presets()
    -- 全局快捷键
    self:register("Ctrl+N", {
        action = "compose",
        label = "新邮件",
        category = "compose",
    })

    self:register("Ctrl+R", {
        action = "reply",
        label = "回复",
        category = "mail",
    })

    self:register("Ctrl+Shift+R", {
        action = "reply_all",
        label = "全部回复",
        category = "mail",
    })

    self:register("Ctrl+F", {
        action = "forward",
        label = "转发",
        category = "mail",
    })

    self:register("Ctrl+S", {
        action = "save",
        label = "保存",
        category = "file",
    })

    self:register("Ctrl+W", {
        action = "close",
        label = "关闭",
        category = "window",
    })

    self:register("Ctrl+Q", {
        action = "quit",
        label = "退出",
        category = "file",
    })

    self:register("Ctrl+Z", {
        action = "undo",
        label = "撤销",
        category = "edit",
    })

    self:register("Ctrl+Y", {
        action = "redo",
        label = "重做",
        category = "edit",
    })

    self:register("Ctrl+X", {
        action = "cut",
        label = "剪切",
        category = "edit",
        mode = "text_input",
    })

    self:register("Ctrl+C", {
        action = "copy",
        label = "复制",
        category = "edit",
        mode = "text_input",
    })

    self:register("Ctrl+V", {
        action = "paste",
        label = "粘贴",
        category = "edit",
        mode = "text_input",
    })

    self:register("Delete", {
        action = "delete",
        label = "删除",
        category = "edit",
    })

    self:register("Ctrl+A", {
        action = "select_all",
        label = "全选",
        category = "edit",
        mode = "text_input",
    })

    self:register("F1", {
        action = "help",
        label = "帮助",
        category = "help",
    })

    self:register("Ctrl+,", {
        action = "settings",
        label = "设置",
        category = "file",
    })

    self:register("Ctrl+G", {
        action = "search",
        label = "搜索",
        category = "search",
    })

    self:register("Ctrl+Shift+G", {
        action = "search_again",
        label = "再次搜索",
        category = "search",
    })
end

-- 注册快捷键
function ShortcutManager:register(keyseq, config)
    local mode = config.mode or "global"
    local context = self:_get_context(mode)

    -- 检测冲突
    local conflict = self:_detect_conflict(keyseq, config)
    if conflict then
        if self.on_conflict then
            self.on_conflict(keyseq, conflict)
        end
        return false
    end

    context.shortcuts[keyseq] = {
        action = config.action,
        label = config.label,
        category = config.category,
        description = config.description,
        callback = config.callback,
        enabled = config.enabled ~= false,
    }

    self.shortcuts[keyseq] = context.shortcuts[keyseq]
    return true
end

-- 注销快捷键
function ShortcutManager:unregister(keyseq)
    self.shortcuts[keyseq] = nil
    self.modes.global.shortcuts[keyseq] = nil
    self.modes.text_input.shortcuts[keyseq] = nil
end

-- 启用/禁用快捷键
function ShortcutManager:set_enabled(keyseq, enabled)
    local shortcut = self.shortcuts[keyseq]
    if shortcut then
        shortcut.enabled = enabled
        return true
    end
    return false
end

-- 检测冲突
function ShortcutManager:_detect_conflict(keyseq, config)
    local existing = self.shortcuts[keyseq]
    if existing and existing.action ~= config.action then
        return existing
    end
    return nil
end

-- 获取上下文
function ShortcutManager:_get_context(mode)
    if mode == "text_input" then
        return self.modes.text_input
    else
        return self.modes.global
    end
end

-- 处理按键
function ShortcutManager:handle_keypress(keyseq, modifiers)
    if not self.enabled then
        return false
    end

    -- 构建完整按键序列
    local full_keyseq = self:_build_keyseq(keyseq, modifiers)

    -- 尝试多个层级
    local shortcuts = self:_get_active_shortcuts()
    local shortcut = shortcuts[full_keyseq]

    if shortcut and shortcut.enabled then
        if shortcut.callback then
            shortcut.callback(shortcut)
        end
        if self.on_execute then
            self.on_execute(shortcut)
        end
        return true
    end

    return false
end

-- 获取活跃快捷键
function ShortcutManager:_get_active_shortcuts()
    if self.current_context then
        return self.current_context.shortcuts
    end
    return self.shortcuts
end

-- 构建按键序列
function ShortcutManager:_build_keyseq(key, modifiers)
    modifiers = modifiers or {}

    local parts = {}
    if modifiers.ctrl then
        table.insert(parts, "Ctrl")
    end
    if modifiers.alt then
        table.insert(parts, "Alt")
    end
    if modifiers.shift then
        table.insert(parts, "Shift")
    end
    if modifiers.meta then
        table.insert(parts, "Meta")
    end

    table.insert(parts, key)

    return table.concat(parts, "+")
end

-- 设置当前上下文
function ShortcutManager:set_context(context_name)
    if context_name then
        self.current_context = self.contexts[context_name]
    else
        self.current_context = nil
    end
end

-- 注册上下文
function ShortcutManager:register_context(name, shortcuts)
    self.contexts[name] = ShortcutManager.new_context()

    for keyseq, config in pairs(shortcuts) do
        self:register_context_shortcut(name, keyseq, config)
    end
end

-- 注册上下文快捷键
function ShortcutManager:register_context_shortcut(context_name, keyseq, config)
    local context = self.contexts[context_name]
    if not context then
        return false
    end

    context.shortcuts[keyseq] = {
        action = config.action,
        label = config.label,
        category = config.category,
        description = config.description,
        callback = config.callback,
        enabled = config.enabled ~= false,
    }

    return true
end

-- 导出快捷键配置
function ShortcutManager:export()
    local result = {}
    for keyseq, shortcut in pairs(self.shortcuts) do
        result[keyseq] = {
            action = shortcut.action,
            label = shortcut.label,
            category = shortcut.category,
            enabled = shortcut.enabled,
        }
    end
    return result
end

-- 导入快捷键配置
function ShortcutManager:import(config)
    for keyseq, shortcut_config in pairs(config) do
        self:register(keyseq, shortcut_config)
    end
end

-- 获取所有快捷键
function ShortcutManager:get_all()
    return self.shortcuts
end

-- 按类别获取快捷键
function ShortcutManager:get_by_category(category)
    local result = {}
    for keyseq, shortcut in pairs(self.shortcuts) do
        if shortcut.category == category then
            result[keyseq] = shortcut
        end
    end
    return result
end

-- 搜索快捷键
function ShortcutManager:search(query)
    local result = {}
    query = query:lower()

    for keyseq, shortcut in pairs(self.shortcuts) do
        if shortcut.label:lower():find(query) or
           shortcut.action:lower():find(query) or
           shortcut.category:lower():find(query) then
            result[keyseq] = shortcut
        end
    end

    return result
end

-- 获取快捷键描述
function ShortcutManager:get_description(keyseq)
    local shortcut = self.shortcuts[keyseq]
    if shortcut then
        return shortcut.label or shortcut.action
    end
    return nil
end

-- 验证快捷键
function ShortcutManager:validate(keyseq)
    if not keyseq or #keyseq == 0 then
        return false, "快捷键不能为空"
    end

    -- 检查是否包含有效修饰键
    local has_modifier = keyseq:match("Ctrl") or
                        keyseq:match("Alt") or
                        keyseq:match("Shift") or
                        keyseq:match("Meta")

    -- 检查按键是否有效
    local key = keyseq:match("[^%+]+$")

    -- 功能键和特殊键
    local special_keys = {
        ["F1"] = true, ["F2"] = true, ["F3"] = true, ["F4"] = true,
        ["F5"] = true, ["F6"] = true, ["F7"] = true, ["F8"] = true,
        ["F9"] = true, ["F10"] = true, ["F11"] = true, ["F12"] = true,
        ["Delete"] = true, ["Insert"] = true, ["Home"] = true,
        ["End"] = true, ["PageUp"] = true, ["PageDown"] = true,
        ["Up"] = true, ["Down"] = true, ["Left"] = true, ["Right"] = true,
        ["Space"] = true, ["Tab"] = true, ["Enter"] = true,
        ["Escape"] = true, ["Backspace"] = true,
    }

    if not special_keys[key] and (#key > 1 or not key:match("%w")) then
        return false, "无效的按键: " .. key
    end

    return true
end

ShortcutManager.MODE = SHORTCUT_MODE

return ShortcutManager
