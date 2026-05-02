--[[
XiYuanTheme - XiYuan Mailbox 主题系统

汐源邮箱 - 潮汐之源，连接无限

提供主题加载、切换、变量替换等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanTheme = {}
XiYuanTheme.__index = XiYuanTheme

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 主题类型
local THEME_TYPE = {
    LIGHT = "light",
    DARK = "dark",
    AUTO = "auto",
}

--- 颜色格式
local COLOR_FORMAT = {
    HEX = "hex",
    RGB = "rgb",
    HSL = "hsl",
}

--- 默认主题
local DEFAULT_THEME = "moonlight"

------------------------------------------------------------------------------
-- XiYuanTheme 实现
------------------------------------------------------------------------------

--- 创建主题管理器 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanTheme 主题管理器 @en Create new instance
function XiYuanTheme.new(options)
    local self = setmetatable({}, XiYuanTheme)

    self._options = {
        theme_dir = options and options.theme_dir or "config/themes",
        default_theme = options and options.default_theme or DEFAULT_THEME,
        cache_enabled = options and options.cache_enabled or true,
    }

    -- 主题存储
    self._themes = {}       -- 主题名 -> 主题数据
    self._active_theme = nil
    self._variables = {}     -- 当前 CSS 变量

    -- 加载内置主题
    self:_load_builtin_themes()

    return self
end

------------------------------------------------------------------------------
-- 主题加载
------------------------------------------------------------------------------

--- 加载主题 @en Load
-- @function load @en Load
-- @tparam string name 主题名 @en Load
-- @treturn boolean 是否成功 @en Load
function XiYuanTheme:load(name)
    -- 检查缓存
    if self._options.cache_enabled and self._themes[name] then
        self._active_theme = name
        self:_update_variables()
        return true
    end

    -- 尝试加载
    local theme, err = self:_load_theme_file(name)
    if not theme then
        return false, err
    end

    self._themes[name] = theme
    self._active_theme = name
    self:_update_variables()

    return true
end

--- 加载主题文件
-- @function _load_theme_file
-- @local
-- @tparam string name 主题名
-- @treturn table|nil 主题数据
function XiYuanTheme:_load_theme_file(name)
    local filepath = self._options.theme_dir .. "/" .. name .. ".toml"

    local file = io.open(filepath, "r")
    if not file then
        return nil, "theme file not found: " .. filepath
    end

    local content = file:read("*a")
    file:close()

    -- 解析 TOML (简化实现)
    return self:_parse_toml(content)
end

--- 解析 TOML (简化实现)
-- @function _parse_toml
-- @local
-- @tparam string content TOML 内容
-- @treturn table 解析后的数据
function XiYuanTheme:_parse_toml(content)
    local data = {}
    local current_section = data

    for raw_line in content:gmatch("[^\r\n]+") do
        local line = raw_line
        -- 跳过注释和空行
        line = line:gsub("^%s*#.*$", ""):gsub("^%s+$", "")
        if line == "" then
            goto continue
        end

        -- 节头
        if line:match("^%[.+%]$") then
            local section_name = line:match("^%[(.+)%]$")
            local keys = {}
            for raw_key in section_name:gmatch("[^.]+") do
                local key = raw_key
                table.insert(keys, key)
            end

            local section = data
            for i, key in ipairs(keys) do
                if i == #keys then
                    section[key] = section[key] or {}
                    current_section = section[key]
                else
                    section[key] = section[key] or {}
                    section = section[key]
                end
            end

            goto continue
        end

        -- 键值对
        local key, value = line:match("^([^=]+)=(.+)$")
        if key and value then
            key = key:gsub("^%s+", ""):gsub("%s+$", "")
            value = value:gsub("^%s+", ""):gsub("%s+$", "")

            -- 解析值
            value = self:_parse_value(value)
            current_section[key] = value
        end

        ::continue::
    end

    return data
end

--- 解析 TOML 值
-- @function _parse_value
-- @local
-- @tparam string value 字符串值
-- @treturn any 解析后的值
function XiYuanTheme:_parse_value(value)
    value = value:gsub("^%s+", ""):gsub("%s+$", "")

    -- 字符串
    if value:match('^"') or value:match("^'") then
        return value:match('^["\'](.*)["\']$') or value
    end

    -- 布尔值
    if value == "true" then
        return true
    end
    if value == "false" then
        return false
    end

    -- 数字
    local num = tonumber(value)
    if num then
        return num
    end

    -- 数组 (简化)
    if value:match("^%[") then
        local items = {}
        for item in value:gmatch("[^,%[%]]+") do
            local parsed = self:_parse_value(item)
            if parsed then
                table.insert(items, parsed)
            end
        end
        return items
    end

    return value
end

--- 加载内置主题
-- @function _load_builtin_themes
-- @local
function XiYuanTheme:_load_builtin_themes()
    -- 月光主题 (深色)
    self._themes["moonlight"] = {
        name = "Moonlight",
        type = THEME_TYPE.DARK,
        description = "汐源月光主题 - 深海与月光的宁静",
        colors = {
            primary = "#4A9EFF",
            primary_hover = "#6BB3FF",
            primary_active = "#3D8AE0",
            secondary = "#8B5CF6",
            accent = "#06B6D4",
            background = "#0F172A",
            background_secondary = "#1E293B",
            surface = "#334155",
            surface_elevated = "#475569",
            text_primary = "#F1F5F9",
            text_secondary = "#94A3B8",
            text_muted = "#64748B",
            border = "#334155",
            border_focus = "#4A9EFF",
            success = "#22C55E",
            warning = "#F59E0B",
            error = "#EF4444",
            info = "#3B82F6",
        },
        typography = {
            font_family = "Inter, -apple-system, BlinkMacSystemFont, sans-serif",
            font_family_mono = "JetBrains Mono, Menlo, Monaco, monospace",
            font_size_xs = "11px",
            font_size_sm = "13px",
            font_size_base = "14px",
            font_size_lg = "16px",
            font_size_xl = "18px",
            font_size_2xl = "24px",
            font_size_3xl = "30px",
            line_height_tight = "1.25",
            line_height_normal = "1.5",
            line_height_relaxed = "1.75",
        },
        spacing = {
            xs = "4px",
            sm = "8px",
            md = "16px",
            lg = "24px",
            xl = "32px",
            xxl = "48px",
        },
        radius = {
            sm = "4px",
            md = "8px",
            lg = "12px",
            xl = "16px",
            full = "9999px",
        },
        shadow = {
            sm = "0 1px 2px 0 rgba(0, 0, 0, 0.3)",
            md = "0 4px 6px -1px rgba(0, 0, 0, 0.3)",
            lg = "0 10px 15px -3px rgba(0, 0, 0, 0.3)",
            xl = "0 20px 25px -5px rgba(0, 0, 0, 0.3)",
        },
        animation = {
            duration_fast = "150ms",
            duration_normal = "250ms",
            duration_slow = "400ms",
            timing_ease = "cubic-bezier(0.4, 0, 0.2, 1)",
            timing_bounce = "cubic-bezier(0.68, -0.55, 0.265, 1.55)",
        },
    }

    -- 海洋主题 (浅色)
    self._themes["ocean"] = {
        name = "Ocean",
        type = THEME_TYPE.LIGHT,
        description = "汐源海洋主题 - 清澈海水与温暖阳光",
        colors = {
            primary = "#0066CC",
            primary_hover = "#0052A3",
            primary_active = "#004080",
            secondary = "#7C3AED",
            accent = "#0891B2",
            background = "#F8FAFC",
            background_secondary = "#F1F5F9",
            surface = "#FFFFFF",
            surface_elevated = "#FFFFFF",
            text_primary = "#0F172A",
            text_secondary = "#475569",
            text_muted = "#94A3B8",
            border = "#E2E8F0",
            border_focus = "#0066CC",
            success = "#16A34A",
            warning = "#D97706",
            error = "#DC2626",
            info = "#2563EB",
        },
        typography = {
            font_family = "Inter, -apple-system, BlinkMacSystemFont, sans-serif",
            font_family_mono = "JetBrains Mono, Menlo, Monaco, monospace",
            font_size_xs = "11px",
            font_size_sm = "13px",
            font_size_base = "14px",
            font_size_lg = "16px",
            font_size_xl = "18px",
            font_size_2xl = "24px",
            font_size_3xl = "30px",
            line_height_tight = "1.25",
            line_height_normal = "1.5",
            line_height_relaxed = "1.75",
        },
        spacing = {
            xs = "4px",
            sm = "8px",
            md = "16px",
            lg = "24px",
            xl = "32px",
            xxl = "48px",
        },
        radius = {
            sm = "4px",
            md = "8px",
            lg = "12px",
            xl = "16px",
            full = "9999px",
        },
        shadow = {
            sm = "0 1px 2px 0 rgba(0, 0, 0, 0.05)",
            md = "0 4px 6px -1px rgba(0, 0, 0, 0.1)",
            lg = "0 10px 15px -3px rgba(0, 0, 0, 0.1)",
            xl = "0 20px 25px -5px rgba(0, 0, 0, 0.1)",
        },
        animation = {
            duration_fast = "150ms",
            duration_normal = "250ms",
            duration_slow = "400ms",
            timing_ease = "cubic-bezier(0.4, 0, 0.2, 1)",
            timing_bounce = "cubic-bezier(0.68, -0.55, 0.265, 1.55)",
        },
    }

    -- 设置默认主题
    self._active_theme = self._options.default_theme
    self:_update_variables()
end

------------------------------------------------------------------------------
-- 主题管理
------------------------------------------------------------------------------

--- 获取当前主题
-- @function get_active_theme
-- @treturn table 主题数据
function XiYuanTheme:get_active_theme()
    return self._themes[self._active_theme]
end

--- 获取主题名
-- @function get_theme_name
-- @treturn string 主题名
function XiYuanTheme:get_theme_name()
    return self._active_theme
end

--- 设置主题
-- @function set_theme
-- @tparam string name 主题名
-- @treturn boolean 是否成功
function XiYuanTheme:set_theme(name)
    return self:load(name)
end

--- 列出所有主题
-- @function list_themes
-- @treturn table 主题列表
function XiYuanTheme:list_themes()
    local themes = {}
    for name, theme in pairs(self._themes) do
        table.insert(themes, {
            name = name,
            display_name = theme.name,
            type = theme.type,
            description = theme.description,
        })
    end
    return themes
end

--- 获取主题类型
-- @function get_theme_type
-- @tparam[opt] string name 主题名
-- @treturn string 主题类型
function XiYuanTheme:get_theme_type(name)
    name = name or self._active_theme
    local theme = self._themes[name]
    return theme and theme.type or THEME_TYPE.DARK
end

--- 切换亮/暗模式
-- @function toggle_mode
-- @tparam[opt] string mode 模式 ("light", "dark", "auto")
function XiYuanTheme:toggle_mode(mode)
    mode = mode or (self:get_theme_type() == THEME_TYPE.DARK and THEME_TYPE.LIGHT or THEME_TYPE.DARK)

    if mode == THEME_TYPE.LIGHT then
        self:load("ocean")
    else
        self:load("moonlight")
    end
end

------------------------------------------------------------------------------
-- CSS 变量
------------------------------------------------------------------------------

--- 获取变量值 @en Get
-- @function get @en Get
-- @tparam string path 变量路径 (如 "colors.primary") @en Get
-- @treturn any 变量值 @en Get
function XiYuanTheme:get(path)
    local keys = {}
    for key in path:gmatch("[^.]+") do
        table.insert(keys, key)
    end

    local value = self._variables
    for _, key in ipairs(keys) do
        if type(value) ~= "table" then
            return nil
        end
        value = value[key]
    end

    return value
end

--- 设置变量值 @en Set
-- @function set @en Set
-- @tparam string path 变量路径 @en Set
-- @param value 变量值 @en Set
function XiYuanTheme:set(path, value)
    local keys = {}
    for key in path:gmatch("[^.]+") do
        table.insert(keys, key)
    end

    local target = self._variables
    for i = 1, #keys - 1 do
        local key = keys[i]
        if not target[key] then
            target[key] = {}
        end
        target = target[key]
    end

    target[keys[#keys]] = value
end

--- 更新 CSS 变量
-- @function _update_variables
-- @local
function XiYuanTheme:_update_variables()
    local theme = self._themes[self._active_theme]
    if not theme then
        return
    end

    self._variables = {
        colors = theme.colors,
        typography = theme.typography,
        spacing = theme.spacing,
        radius = theme.radius,
        shadow = theme.shadow,
        animation = theme.animation,
    }
end

--- 获取所有变量
-- @function get_all
-- @treturn table 所有变量
function XiYuanTheme:get_all()
    return self._variables
end

------------------------------------------------------------------------------
-- CSS 生成
------------------------------------------------------------------------------

--- 生成 CSS
-- @function generate_css
-- @tparam[opt] string selector 选择器前缀
-- @treturn string CSS 字符串
function XiYuanTheme:generate_css(selector)
    selector = selector or ":root"

    local css = {selector .. " {"}

    -- 颜色
    for key, value in pairs(self._variables.colors or {}) do
        table.insert(css, string.format("  --color-%s: %s;", key, value))
    end

    -- 字体
    for key, value in pairs(self._variables.typography or {}) do
        local var_key = key:gsub("_", "-")
        table.insert(css, string.format("  --font-%s: %s;", var_key, value))
    end

    -- 间距
    for key, value in pairs(self._variables.spacing or {}) do
        table.insert(css, string.format("  --spacing-%s: %s;", key, value))
    end

    -- 圆角
    for key, value in pairs(self._variables.radius or {}) do
        table.insert(css, string.format("  --radius-%s: %s;", key, value))
    end

    -- 阴影
    for key, value in pairs(self._variables.shadow or {}) do
        table.insert(css, string.format("  --shadow-%s: %s;", key, value))
    end

    -- 动画
    for key, value in pairs(self._variables.animation or {}) do
        table.insert(css, string.format("  --animation-%s: %s;", key, value))
    end

    table.insert(css, "}")

    return table.concat(css, "\n")
end

--- 生成内联样式
-- @function generate_inline_style
-- @tparam table styles 样式表
-- @treturn string 内联样式字符串
function XiYuanTheme:generate_inline_style(styles)
    local parts = {}

    for key, value in pairs(styles) do
        local css_key = key:gsub("_", "-"):gsub("%u", function(c) return "-" .. c:lower() end)
        table.insert(parts, css_key .. ": " .. tostring(value))
    end

    return table.concat(parts, "; ")
end

--- 获取颜色
-- @function color
-- @tparam string name 颜色名
-- @tparam[opt] number alpha 透明度 (0-1)
-- @treturn string 颜色值
function XiYuanTheme:color(name, alpha)
    local value = self:get("colors." .. name)
    if not value then
        return "transparent"
    end

    if alpha and alpha < 1 then
        -- 转换为 rgba
        value = self:_hex_to_rgba(value, alpha)
    end

    return value
end

--- 十六进制转 RGBA
-- @function _hex_to_rgba
-- @local
-- @tparam string hex 十六进制颜色
-- @tparam number alpha 透明度
-- @treturn string RGBA 颜色
function XiYuanTheme:_hex_to_rgba(hex, alpha)
    hex = hex:gsub("#", "")
    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)

    if not r or not g or not b then
        return hex
    end

    return string.format("rgba(%d, %d, %d, %f)", r, g, b, alpha)
end

--- 获取间距
-- @function spacing
-- @tparam string name 间距名
-- @treturn string 间距值
function XiYuanTheme:spacing(name)
    return self:get("spacing." .. name) or "0"
end

--- 获取字体大小
-- @function font_size
-- @tparam string name 字号名
-- @treturn string 字号值
function XiYuanTheme:font_size(name)
    return self:get("typography.font_size_" .. name) or "14px"
end

--- 获取圆角
-- @function border_radius
-- @tparam string name 圆角名
-- @treturn string 圆角值
function XiYuanTheme:border_radius(name)
    return self:get("radius." .. name) or "0"
end

--- 获取阴影
-- @function box_shadow
-- @tparam string name 阴影名
-- @treturn string 阴影值
function XiYuanTheme:box_shadow(name)
    return self:get("shadow." .. name) or "none"
end

------------------------------------------------------------------------------
-- 组件样式
------------------------------------------------------------------------------

--- 获取按钮样式
-- @function button_style
-- @tparam string variant 变体 ("primary", "secondary", "ghost")
-- @tparam string size 尺寸 ("sm", "md", "lg")
-- @treturn table 样式对象
function XiYuanTheme:button_style(variant, size)
    variant = variant or "primary"
    size = size or "md"

    local styles = {
        display = "inline-flex",
        align_items = "center",
        justify_content = "center",
        font_weight = "500",
        border_radius = self:border_radius("md"),
        cursor = "pointer",
        transition = "all " .. (self:get("animation.duration_fast") or "150ms"),
    }

    -- 尺寸
    if size == "sm" then
        styles.padding = self:spacing("xs") .. " " .. self:spacing("sm")
        styles.font_size = self:font_size("sm")
    elseif size == "lg" then
        styles.padding = self:spacing("md") .. " " .. self:spacing("lg")
        styles.font_size = self:font_size("lg")
    else
        styles.padding = self:spacing("sm") .. " " .. self:spacing("md")
        styles.font_size = self:font_size("base")
    end

    -- 变体
    if variant == "primary" then
        styles.background = self:color("primary")
        styles.color = self:color("background")
        styles.border = "none"
        styles.box_shadow = self:box_shadow("sm")
    elseif variant == "secondary" then
        styles.background = self:color("surface")
        styles.color = self:color("text_primary")
        styles.border = "1px solid " .. self:color("border")
    elseif variant == "ghost" then
        styles.background = "transparent"
        styles.color = self:color("text_secondary")
        styles.border = "none"
    elseif variant == "danger" then
        styles.background = self:color("error")
        styles.color = "#FFFFFF"
        styles.border = "none"
    end

    return styles
end

--- 获取卡片样式
-- @function card_style
-- @tparam[opt] table options 选项
-- @treturn table 样式对象
function XiYuanTheme:card_style(options)
    options = options or {}
    local elevated = options.elevated or false

    return {
        background = self:color("surface"),
        border_radius = self:border_radius("lg"),
        padding = self:spacing("md"),
        box_shadow = elevated and self:box_shadow("md") or self:box_shadow("sm"),
        border = "1px solid " .. self:color("border"),
    }
end

--- 获取输入框样式
-- @function input_style
-- @tparam[opt] table options 选项
-- @treturn table 样式对象
function XiYuanTheme:input_style(options)
    options = options or {}
    local size = options.size or "md"

    local styles = {
        background = self:color("background"),
        color = self:color("text_primary"),
        border = "1px solid " .. self:color("border"),
        border_radius = self:border_radius("md"),
        font_family = self:get("typography.font_family"),
        outline = "none",
        transition = "border-color " .. (self:get("animation.duration_fast") or "150ms"),
    }

    -- 尺寸
    if size == "sm" then
        styles.padding = self:spacing("xs") .. " " .. self:spacing("sm")
        styles.font_size = self:font_size("sm")
    elseif size == "lg" then
        styles.padding = self:spacing("md") .. " " .. self:spacing("lg")
        styles.font_size = self:font_size("lg")
    else
        styles.padding = self:spacing("sm") .. " " .. self:spacing("md")
        styles.font_size = self:font_size("base")
    end

    return styles
end

------------------------------------------------------------------------------
-- 别名方法 (兼容测试)
------------------------------------------------------------------------------

--- 获取当前主题 ID (别名)
---@return string
function XiYuanTheme:get_current_theme_id()
    local theme = self:get_active_theme()
    if not theme then
        return nil
    end
    -- 尝试多种可能的 ID 字段
    return theme.id or theme.name:lower() or nil
end

--- 加载主题 (别名)
---@param name string 主题名称
---@return table|nil, string|nil
function XiYuanTheme:load_theme(name)
    -- load 方法返回 (boolean, err)，需要转换为 (theme|nil, err)
    local ok, err = self:load(name)
    if ok then
        return self:get_active_theme(), nil
    else
        return nil, err
    end
end

--- 获取当前主题 (别名)
---@return table|nil
function XiYuanTheme:get_current_theme()
    return self:get_active_theme()
end

--- 应用主题
---@param name string 主题名称
---@return boolean, string|nil
function XiYuanTheme:apply_theme(name)
    local theme, err = self:load(name)
    if not theme then
        return false, err
    end
    self:_update_theme(theme)
    return true
end

--- 更新主题
---@param theme table 主题对象
function XiYuanTheme:_update_theme(theme)
    self._current_theme = theme
    self:_update_variables()
end

--- 检查主题是否存在
---@param name string 主题名称
---@return boolean
function XiYuanTheme:theme_exists(name)
    local themes = self:list_themes()
    for _, t in ipairs(themes) do
        if t.id == name or t.name == name then
            return true
        end
    end
    return false
end

--- 验证颜色格式
---@param color string 颜色值
---@return boolean
function XiYuanTheme:is_valid_color(color)
    if not color then
        return false
    end
    -- 十六进制颜色 (3位或6位)
    if color:match("^#%x%x%x$") or color:match("^#%x%x%x%x%x%x$") or color:match("^#%x%x%x%x%x%x%x%x$") then
        return true
    end
    -- RGB/RGBA
    if color:match("^rgba?%(%d+%s*,%s*%d+%s*,%s*%d+%s*[,)]") then
        return true
    end
    -- 命名颜色
    local named = {
        black = true, white = true, red = true, green = true, blue = true,
        yellow = true, cyan = true, magenta = true, transparent = true,
    }
    return named[color:lower()] == true
end

--- 获取所有主题 (别名)
---@return table[]
function XiYuanTheme:get_all_themes()
    return self:list_themes()
end

--- 获取主题路径
---@param name string 主题名称
---@return string
function XiYuanTheme:get_theme_path(name)
    local theme_dir = self._theme_dir or (self._options and self._options.theme_dir) or "./themes"
    return theme_dir .. "/" .. name
end

--- 验证主题
---@param theme table 主题对象
---@return boolean, string|nil
function XiYuanTheme:validate_theme(theme)
    if not theme then
        return false, "Theme is nil"
    end

    if not theme.id or type(theme.id) ~= "string" then
        return false, "Theme must have a valid id"
    end

    if not theme.name or type(theme.name) ~= "string" then
        return false, "Theme must have a valid name"
    end

    -- 验证颜色
    if theme.colors then
        for key, value in pairs(theme.colors) do
            if not self:is_valid_color(value) then
                return false, "Invalid color value for " .. key
            end
        end
    end

    return true
end

--- 设置主题目录
---@param dir string 主题目录路径
function XiYuanTheme:set_theme_dir(dir)
    self._theme_dir = dir
    if self._options then
        self._options.theme_dir = dir
    end
end

--- 获取 CSS 变量
---@return table
function XiYuanTheme:get_css_variables()
    local vars = {}
    for key, value in pairs(self._variables or {}) do
        vars[key] = value
    end
    return vars
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanTheme.new,

    -- 常量
    TYPE = THEME_TYPE,
    COLOR_FORMAT = COLOR_FORMAT,
}
