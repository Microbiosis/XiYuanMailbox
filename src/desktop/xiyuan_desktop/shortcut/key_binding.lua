--[[
  xiyuan_desktop/shortcut/key_binding.lua - 按键绑定

  提供按键解析、转换和按键序列处理
]]

local KeyBinding = {}
KeyBinding.__index = KeyBinding

-- 按键修饰符
local MODIFIER = {
    CTRL = "ctrl",
    ALT = "alt",
    SHIFT = "shift",
    META = "meta",
}

-- 特殊键码映射
local KEY_MAP = {
    -- 功能键
    ["f1"] = "F1", ["f2"] = "F2", ["f3"] = "F3", ["f4"] = "F4",
    ["f5"] = "F5", ["f6"] = "F6", ["f7"] = "F7", ["f8"] = "F8",
    ["f9"] = "F9", ["f10"] = "F10", ["f11"] = "F11", ["f12"] = "F12",

    -- 方向键
    ["up"] = "Up", ["down"] = "Down", ["left"] = "Left", ["right"] = "Right",

    -- 控制键
    ["escape"] = "Escape", ["esc"] = "Escape",
    ["enter"] = "Enter", ["return"] = "Enter",
    ["tab"] = "Tab",
    ["space"] = "Space",
    ["backspace"] = "Backspace", ["bs"] = "Backspace",
    ["delete"] = "Delete", ["del"] = "Delete",
    ["insert"] = "Insert", ["ins"] = "Insert",
    ["home"] = "Home",
    ["end"] = "End",
    ["pageup"] = "PageUp", ["pgup"] = "PageUp",
    ["pagedown"] = "PageDown", ["pgdn"] = "PageDown",

    -- 符号
    ["minus"] = "-", ["dash"] = "-",
    ["plus"] = "+", ["equals"] = "=",
    ["period"] = ".", ["dot"] = ".",
    ["comma"] = ",", ["comma"] = ",",
    ["slash"] = "/", ["backslash"] = "\\",
    ["backslash"] = "\\",
    ["semicolon"] = ";",
    ["quote"] = "'",
    ["backquote"] = "`",
    ["bracketleft"] = "[", ["bracketright"] = "]",
    ["braceleft"] = "{", ["braceright"] = "}",
    ["pipe"] = "|",
    ["less"] = "<", ["greater"] = ">",
}

-- 创建按键绑定
function KeyBinding.new(config)
    local self = setmetatable({}, KeyBinding)

    self.key = nil           -- 主键
    self.modifiers = {}      -- 修饰键 { ctrl, alt, shift, meta }
    self.keyseq = nil         -- 原始按键序列
    self.description = nil    -- 描述
    self.action = nil         -- 关联动作
    self.context = nil       -- 上下文
    self.enabled = true      -- 是否启用

    if config then
        self:parse(config.keyseq)
        self.description = config.description
        self.action = config.action
        self.context = config.context
        self.enabled = config.enabled ~= false
    end

    return self
end

-- 解析按键序列
function KeyBinding:parse(keyseq)
    self.keyseq = keyseq
    self.modifiers = {}

    local parts = {}
    for part in keyseq:gmatch("[^%+]+") do
        table.insert(parts, part:lower())
    end

    -- 最后一个部分是非修饰键
    local key_part = parts[#parts]
    self.key = self:_normalize_key(key_part)

    -- 其他部分是修饰键
    for i = 1, #parts - 1 do
        local mod = parts[i]:lower()
        if mod == "ctrl" or mod == "control" then
            self.modifiers.ctrl = true
        elseif mod == "alt" then
            self.modifiers.alt = true
        elseif mod == "shift" then
            self.modifiers.shift = true
        elseif mod == "meta" or mod == "cmd" or mod == "command" or mod == "win" then
            self.modifiers.meta = true
        end
    end

    return self
end

-- 规范化按键
function KeyBinding:_normalize_key(key)
    local normalized = KEY_MAP[key:lower()]
    if normalized then
        return normalized
    end

    -- 单字符按键直接返回大写
    if #key == 1 then
        return key:upper()
    end

    return key
end

-- 检查是否匹配
function KeyBinding:matches(key, modifiers)
    modifiers = modifiers or {}

    -- 检查修饰键
    if self.modifiers.ctrl and not modifiers.ctrl then
        return false
    end
    if self.modifiers.alt and not modifiers.alt then
        return false
    end
    if self.modifiers.shift and not modifiers.shift then
        return false
    end
    if self.modifiers.meta and not modifiers.meta then
        return false
    end

    -- 检查主键
    return self.key == key
end

-- 从原始事件创建绑定
function KeyBinding.from_event(key_name, modifiers, event)
    local keyseq = KeyBinding.build_keyseq(key_name, modifiers)
    return KeyBinding.new({
        keyseq = keyseq,
    })
end

-- 构建按键序列字符串
function KeyBinding.build_keyseq(key, modifiers)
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

-- 转换为可读字符串
function KeyBinding:to_string()
    if self.keyseq then
        return self.keyseq
    end

    local parts = {}
    if self.modifiers.ctrl then
        table.insert(parts, "Ctrl")
    end
    if self.modifiers.alt then
        table.insert(parts, "Alt")
    end
    if self.modifiers.shift then
        table.insert(parts, "Shift")
    end
    if self.modifiers.meta then
        table.insert(parts, "Meta")
    end

    table.insert(parts, self.key)

    return table.concat(parts, "+")
end

-- 获取显示名称
function KeyBinding:get_display_name()
    local names = {
        ctrl = "Ctrl",
        alt = "Alt",
        shift = "Shift",
        meta = "⌘",
    }

    local parts = {}
    for mod, _ in pairs(self.modifiers) do
        table.insert(parts, names[mod] or mod)
    end

    table.insert(parts, self.key)

    return table.concat(parts, "+")
end

-- 获取哈希值（用于快速比较）
function KeyBinding:get_hash()
    local mod_str = ""
    if self.modifiers.ctrl then mod_str = mod_str .. "C" end
    if self.modifiers.alt then mod_str = mod_str .. "A" end
    if self.modifiers.shift then mod_str = mod_str .. "S" end
    if self.modifiers.meta then mod_str = mod_str .. "M" end

    return mod_str .. ":" .. self.key
end

-- 克隆绑定
function KeyBinding:clone()
    local copy = KeyBinding.new()
    copy.key = self.key
    copy.modifiers = {}
    for k, v in pairs(self.modifiers) do
        copy.modifiers[k] = v
    end
    copy.keyseq = self.keyseq
    copy.description = self.description
    copy.action = self.action
    copy.context = self.context
    copy.enabled = self.enabled
    return copy
end

-- 设置修饰键
function KeyBinding:set_modifier(mod, enabled)
    self.modifiers[mod] = enabled
    self.keyseq = self:to_string()
end

-- 设置启用状态
function KeyBinding:set_enabled(enabled)
    self.enabled = enabled
end

-- 检查是否为简单按键（无修饰键）
function KeyBinding:is_simple()
    return not self.modifiers.ctrl and
           not self.modifiers.alt and
           not self.modifiers.shift and
           not self.modifiers.meta
end

-- 检查是否为组合键
function KeyBinding:is_chord()
    local count = 0
    for _ in pairs(self.modifiers) do
        count = count + 1
    end
    return count > 1
end

KeyBinding.MODIFIER = MODIFIER

return KeyBinding
