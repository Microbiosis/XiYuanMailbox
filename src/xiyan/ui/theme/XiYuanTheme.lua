--[[
XiYuanTheme — 主题引擎（Proton Mail 灵感）
支持 8 套内置主题，从 config/themes/*.toml 加载
实时切换、IUP 原生控件适配、TUI 颜色映射
]]

local XiYuanTheme = {}
XiYuanTheme.__index = XiYuanTheme

------------------------------------------------------------------------------
-- 常量
------------------------------------------------------------------------------

local THEME_TYPE = { LIGHT = "light", DARK = "dark", AUTO = "auto" }
local COLOR_FORMAT = { HEX = "hex", RGB = "rgb", HSL = "hsl" }
local DEFAULT_THEME = "moonlight"
local BUILTIN_THEMES = {
    "proton", "carbon", "snow", "ivory",
    "ebony", "monokai", "classic", "legacy", "moonlight",
}

------------------------------------------------------------------------------
-- TOML 解析
------------------------------------------------------------------------------

local function parse_toml(content)
    local data = {}
    local current = data
    local section_path = {}

    for raw in content:gmatch("[^\r\n]+") do
        local line = raw:match("^%s*(.-)%s*$")  -- trim
        if line == "" or line:sub(1, 1) == "#" then
            goto continue
        end

        -- [section]
        local sec = line:match("^%[(.+)%]$")
        if sec then
            current = data
            section_path = {}
            for part in sec:gmatch("[^.]+") do
                local k = part:match("^%s*(.-)%s*$")
                table.insert(section_path, k)
                current[k] = current[k] or {}
                current = current[k]
            end
            goto continue
        end

        -- key = value
        local k, v = line:match("^%s*([^=]+)%s*=%s*(.+)$")
        if k then
            k = k:match("^%s*(.-)%s*$")
            v = v:match("^%s*(.-)%s*$")

            -- string
            if v:match('^".*"$') or v:match("^'.*'$") then
                v = v:sub(2, -2)
            -- boolean
            elseif v == "true" then v = true
            elseif v == "false" then v = false
            -- number
            elseif tonumber(v) then v = tonumber(v)
            end

            current[k] = v
        end

        ::continue::
    end

    return data
end

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

function XiYuanTheme.new(options)
    local self = setmetatable({}, XiYuanTheme)
    self._options = {
        theme_dir = (options and options.theme_dir) or "config/themes",
        default_theme = (options and options.default_theme) or DEFAULT_THEME,
    }
    self._themes = {}
    self._active_theme = nil
    self._variables = {}
    self._listeners = {}

    -- 加载全部内置主题
    for _, name in ipairs(BUILTIN_THEMES) do
        self:load_theme_file(name)
    end

    -- 设置默认
    self:activate(self._options.default_theme)
    return self
end

------------------------------------------------------------------------------
-- 主题加载
------------------------------------------------------------------------------

function XiYuanTheme:load_theme_file(name)
    local path = self._options.theme_dir .. "/" .. name .. ".toml"
    local f = io.open(path, "r")
    if not f then
        return false, "file not found: " .. path
    end
    local content = f:read("*a")
    f:close()
    local data = parse_toml(content)
    if data then
        self._themes[name] = data
        return true
    end
    return false, "parse error"
end

function XiYuanTheme:activate(name)
    local theme = self._themes[name]
    if not theme then
        -- 尝试从文件加载
        local ok = self:load_theme_file(name)
        if not ok then return false, "theme not found: " .. name end
        theme = self._themes[name]
    end
    self._active_theme = name
    self._variables = theme
    self:_notify("changed", name, theme)
    return true
end

--- 别名
function XiYuanTheme:load(name)
    return self:activate(name)
end

function XiYuanTheme:set_theme(name)
    return self:activate(name)
end

function XiYuanTheme:apply_theme(name)
    return self:activate(name)
end

function XiYuanTheme:load_theme(name)
    local theme = self._themes[name]
    if not theme then
        local ok = self:load_theme_file(name)
        if not ok then return nil, "not found: " .. name end
        theme = self._themes[name]
    end
    self._active_theme = name
    self._variables = theme
    return theme
end

------------------------------------------------------------------------------
-- 主题查询
------------------------------------------------------------------------------

function XiYuanTheme:get_active_theme()
    return self._variables
end

function XiYuanTheme:get_current_theme()
    return self._variables
end

function XiYuanTheme:get_theme_name()
    return self._active_theme
end

function XiYuanTheme:get_current_theme_id()
    local t = self._variables
    return t and t.meta and t.meta.name
end

function XiYuanTheme:get_theme_type()
    local t = self._variables
    return (t and t.meta and t.meta.type) or "dark"
end

function XiYuanTheme:is_dark()
    return self:get_theme_type() == "dark"
end

function XiYuanTheme:is_light()
    return self:get_theme_type() == "light"
end

function XiYuanTheme:get_type()
    return self:get_theme_type()
end

function XiYuanTheme:list_themes()
    local result = {}
    for name, t in pairs(self._themes) do
        table.insert(result, {
            id = name,
            name = t.meta and t.meta.name or name,
            type = t.meta and t.meta.type or "dark",
            description = t.meta and t.meta.description,
        })
    end
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

function XiYuanTheme:get_all_themes()
    return self:list_themes()
end

function XiYuanTheme:theme_exists(name)
    return self._themes[name] ~= nil
end

function XiYuanTheme:get_theme_path(name)
    local dir = self._themes_dir or self._options.theme_dir
    return dir and (dir .. "/" .. name) or nil
end

function XiYuanTheme:set_theme_dir(path)
    self._themes_dir = path
    self._options.theme_dir = path
end

------------------------------------------------------------------------------
-- 变量访问
------------------------------------------------------------------------------

function XiYuanTheme:get(path)
    local keys = {}
    for k in path:gmatch("[^.]+") do
        table.insert(keys, k)
    end
    local v = self._variables
    for _, k in ipairs(keys) do
        if type(v) ~= "table" then return nil end
        v = v[k]
    end
    return v
end

function XiYuanTheme:color(name)
    -- 尝试从 accent、sidebar、content、functional、mail 取
    local t = self._variables
    if not t then return "#000000" end
    if t.accent and t.accent[name] then return t.accent[name] end
    if t.sidebar and t.sidebar[name] then return t.sidebar[name] end
    if t.content and t.content[name] then return t.content[name] end
    if t.functional and t.functional[name] then return t.functional[name] end
    if t.mail and t.mail[name] then return t.mail[name] end
    return "#000000"
end

--- 返回 IUP 格式的 RGB 字符串（"R G B"）
function XiYuanTheme:color_iup(name)
    local hex = self:color(name)
    hex = hex:gsub("#", "")
    local r = tonumber(hex:sub(1, 2), 16) or 0
    local g = tonumber(hex:sub(3, 4), 16) or 0
    local b = tonumber(hex:sub(5, 6), 16) or 0
    return string.format("%d %d %d", r, g, b)
end

function XiYuanTheme:get_all()
    return self._variables
end

function XiYuanTheme:get_css_variables()
    return self._variables
end

------------------------------------------------------------------------------
-- 模式切换
------------------------------------------------------------------------------

function XiYuanTheme:toggle_mode()
    if self:is_dark() then
        for _, t in pairs(self._themes) do
            if t.meta and t.meta.type == "light" then
                return self:activate(t.meta.name:lower())
            end
        end
    else
        for _, t in pairs(self._themes) do
            if t.meta and t.meta.type == "dark" then
                return self:activate(t.meta.name:lower())
            end
        end
    end
end

------------------------------------------------------------------------------
-- 事件
------------------------------------------------------------------------------

function XiYuanTheme:on(event, fn)
    self._listeners[event] = self._listeners[event] or {}
    table.insert(self._listeners[event], fn)
end

function XiYuanTheme:_notify(event, ...)
    for _, fn in ipairs(self._listeners[event] or {}) do
        pcall(fn, ...)
    end
end

------------------------------------------------------------------------------
-- 兼容方法
------------------------------------------------------------------------------

function XiYuanTheme:generate_css(selector)
    selector = selector or ":root"
    local lines = { selector .. " {" }
    local t = self._variables
    if not t then return "" end

    local function emit(prefix, section)
        if type(section) ~= "table" then return end
        for k, v in pairs(section) do
            if type(v) == "string" then
                table.insert(lines, string.format("  --%s-%s: %s;", prefix, k, v))
            end
        end
    end
    emit("color", t.accent)
    emit("sidebar", t.sidebar)
    emit("content", t.content)
    emit("fn", t.functional)
    emit("mail", t.mail)
    table.insert(lines, "}")
    return table.concat(lines, "\n")
end

function XiYuanTheme:generate_inline_style(styles)
    local parts = {}
    for k, v in pairs(styles) do
        local css_key = k:gsub("_", "-")
        table.insert(parts, css_key .. ": " .. tostring(v))
    end
    return table.concat(parts, "; ")
end

function XiYuanTheme:is_valid_color(c)
    if not c then return false end
    if c:match("^#%x%x%x$") or c:match("^#%x%x%x%x%x%x$") then return true end
    if c:match("^rgba?%(") then return true end
    return false
end

function XiYuanTheme:validate_theme(t)
    if not t then return false, "nil" end
    if not t.meta or not t.meta.name then return false, "missing meta.name" end
    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanTheme.TYPE = THEME_TYPE
XiYuanTheme.COLOR_FORMAT = COLOR_FORMAT
XiYuanTheme.BUILTIN = BUILTIN_THEMES

return XiYuanTheme
