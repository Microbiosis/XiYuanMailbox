--[[
XiYuanTheme.lua - XiYuan Mailbox 主题管理器

汐源邮箱 - 潮汐之源，连接无限

主题管理器负责主题的加载、应用、切换和验证。
]]

local XiYuanPaths = require("xiyan.core.XiYuanPaths")

local XiYuanTheme = {}
XiYuanTheme.__index = XiYuanTheme

-- 主题类型
XiYuanTheme.TYPE = {
    LIGHT = "light",
    DARK = "dark",
    AUTO = "auto",
}

-- 默认主题目录
local DEFAULT_THEME_DIR = "./themes"
local DEFAULT_THEME = "moonlight"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建主题管理器实例
-- @tparam table options 配置选项
-- @tparam string options.theme_dir 主题目录
-- @tparam string options.current_theme 当前主题
-- @treturn XiYuanTheme 主题管理器实例
function XiYuanTheme.new(options)
    local self = setmetatable({}, XiYuanTheme)

    options = options or {}

    -- 目录配置
    self._theme_dir = options.theme_dir or DEFAULT_THEME_DIR
    self._current_theme = options.current_theme or DEFAULT_THEME

    -- 主题缓存
    self._themes = {}
    self._current = nil

    -- 加载主题
    self:_load_current_theme()

    return self
end

------------------------------------------------------------------------------
-- 主题加载
------------------------------------------------------------------------------

--- 加载当前主题
-- @local
function XiYuanTheme:_load_current_theme()
    local theme = self:load_theme(self._current_theme)
    if theme then
        self._current = theme
    end
end

--- 加载主题
-- @tparam string theme_id 主题 ID
-- @treturn table|nil 主题数据
function XiYuanTheme:load_theme(theme_id)
    -- 检查缓存
    if self._themes[theme_id] then
        return self._themes[theme_id]
    end

    -- 加载主题文件
    local theme_path = XiYuanPaths.join(self._theme_dir, theme_id, "theme.toml")
    if not XiYuanPaths.exists(theme_path) then
        return nil, "Theme not found: " .. theme_id
    end

    -- 解析主题
    local theme, err = self:parse_theme(theme_path)
    if not theme then
        return nil, err
    end

    -- 处理继承
    if theme.parent then
        local parent_theme = self:load_theme(theme.parent)
        if parent_theme then
            theme = self:_merge_themes(parent_theme, theme)
        end
    end

    -- 缓存主题
    self._themes[theme_id] = theme

    return theme
end

--- 解析主题文件
-- @tparam string path 主题文件路径
-- @treturn table|nil, string 主题数据和错误信息
function XiYuanTheme:parse_theme(path)
    -- 简化的 TOML 解析
    local content, err = self:_read_file(path)
    if not content then
        return nil, err
    end

    local theme = {
        _path = path,
    }

    -- 解析主题元数据
    local meta_section = content:match("%[theme%](.-)\n\n")
    if meta_section then
        theme.id = self:_extract_value(meta_section, "id") or XiYuanPaths.basename(XiYuanPaths.dirname(path))
        theme.name = self:_extract_value(meta_section, "name") or theme.id
        theme.version = self:_extract_value(meta_section, "version") or "1.0.0"
        theme.description = self:_extract_value(meta_section, "description") or ""
        theme.author = self:_extract_value(meta_section, "author") or ""
        theme.type = self:_extract_value(meta_section, "type") or XiYuanTheme.TYPE.DARK
        theme.parent = self:_extract_value(meta_section, "parent")
    end

    -- 解析颜色
    theme.colors = self:_parse_section(content, "colors")

    -- 解析字体
    theme.fonts = self:_parse_section(content, "fonts")

    -- 解析效果
    theme.effects = self:_parse_section(content, "effects")

    -- 解析尺寸
    theme.sizes = self:_parse_section(content, "sizes")

    -- 解析边框
    theme.borders = self:_parse_section(content, "borders")

    -- 验证主题
    local valid, validation_err = self:validate_theme(theme)
    if not valid then
        return nil, validation_err
    end

    return theme
end

--- 读取文件内容
-- @local
-- @tparam string path 文件路径
-- @treturn string|nil 文件内容
function XiYuanTheme:_read_file(path)
    local file, err = io.open(path, "r")
    if not file then
        return nil, err
    end

    local content = file:read("*a")
    file:close()
    return content
end

--- 提取值
-- @local
-- @tparam string section 内容段
-- @tparam string key 键名
-- @treturn string|nil 值
function XiYuanTheme:_extract_value(section, key)
    -- 匹配 key = "value" 或 key = value
    local quoted = section:match(key .. '%s*=%s*"(.-)"')
    if quoted then
        return quoted
    end
    local unquoted = section:match(key .. '%s*=%s*(%S+)')
    return unquoted
end

--- 解析配置段
-- @local
-- @tparam string content 完整内容
-- @tparam string section_name 段名
-- @treturn table 配置表
function XiYuanTheme:_parse_section(content, section_name)
    local section = content:match("%[" .. section_name .. "%](.-)\n\n")
    if not section then
        section = content:match("%[" .. section_name .. "%](.-)$")
    end
    if not section then
        return {}
    end

    local result = {}
    for key, value in section:gmatch("(%S+)%s*=%s*\"?([^\n\"]+)\"?") do
        -- 去除引号
        value = value:gsub('^"(.-)"$', "%1")
        result[key] = value
    end

    return result
end

--- 合并主题 (继承)
-- @local
-- @tparam table parent 父主题
-- @tparam table child 子主题
-- @treturn table 合并后的主题
function XiYuanTheme:_merge_themes(parent, child)
    local merged = {}

    -- 复制父主题
    for k, v in pairs(parent) do
        if type(v) == "table" then
            merged[k] = {}
            for kk, vv in pairs(v) do
                merged[k][kk] = vv
            end
        else
            merged[k] = v
        end
    end

    -- 覆盖子主题
    for k, v in pairs(child) do
        if type(v) == "table" then
            merged[k] = merged[k] or {}
            for kk, vv in pairs(v) do
                merged[k][kk] = vv
            end
        else
            merged[k] = v
        end
    end

    return merged
end

------------------------------------------------------------------------------
-- 主题验证
------------------------------------------------------------------------------

--- 验证主题
-- @tparam table theme 主题数据
-- @treturn boolean, string 验证结果和错误信息
function XiYuanTheme:validate_theme(theme)
    -- 检查必需字段
    if not theme.id or theme.id == "" then
        return false, "Theme ID is required"
    end

    if not theme.name or theme.name == "" then
        return false, "Theme name is required"
    end

    -- 检查颜色
    if theme.colors then
        for color_name, color_value in pairs(theme.colors) do
            if not self:is_valid_color(color_value) then
                return false, "Invalid color value: " .. color_value
            end
        end
    end

    return true
end

--- 验证颜色值
-- @tparam string color 颜色值
-- @treturn boolean 是否有效
function XiYuanTheme:is_valid_color(color)
    if not color then
        return false
    end

    -- 十六进制颜色 #RGB 或 #RRGGBB
    if color:match("^#%x%x%x$") or color:match("^#%x%x%x%x%x%x$") then
        return true
    end

    -- rgb() 或 rgba()
    if color:match("^rgba?%s*%(") then
        return true
    end

    -- 颜色名称 (简化)
    local named_colors = {
        black = true, white = true, red = true, green = true, blue = true,
        yellow = true, cyan = true, magenta = true, transparent = true,
    }
    if named_colors[color:lower()] then
        return true
    end

    return false
end

------------------------------------------------------------------------------
-- 主题应用
------------------------------------------------------------------------------

--- 获取当前主题
-- @treturn table 主题数据
function XiYuanTheme:get_current_theme()
    return self._current or self._themes[self._current_theme]
end

--- 应用主题
-- @tparam string theme_id 主题 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanTheme:apply_theme(theme_id)
    local theme, err = self:load_theme(theme_id)
    if not theme then
        return false, err
    end

    self._current_theme = theme_id
    self._current = theme

    -- 触发主题变更事件
    self:_emit("theme_changed", theme)

    return true
end

--- 获取 CSS 变量
-- @treturn table CSS 变量表
function XiYuanTheme:get_css_variables()
    local theme = self:get_current_theme()
    if not theme then
        return {}
    end

    local vars = {}

    -- 颜色变量
    if theme.colors then
        for name, value in pairs(theme.colors) do
            vars["--" .. name] = value
        end
    end

    -- 字体变量
    if theme.fonts then
        for name, value in pairs(theme.fonts) do
            vars["--font-" .. name] = value
        end
    end

    -- 效果变量
    if theme.effects then
        for name, value in pairs(theme.effects) do
            vars["--effect-" .. name] = value
        end
    end

    -- 尺寸变量
    if theme.sizes then
        for name, value in pairs(theme.sizes) do
            vars["--size-" .. name] = value
        end
    end

    -- 边框变量
    if theme.borders then
        for name, value in pairs(theme.borders) do
            vars["--border-" .. name] = value
        end
    end

    return vars
end

--- 生成 CSS
-- @treturn string CSS 样式字符串
function XiYuanTheme:generate_css()
    local vars = self:get_css_variables()
    local css = ":root {\n"

    for name, value in pairs(vars) do
        css = css .. "    " .. name .. ": " .. value .. ";\n"
    end

    css = css .. "}\n"
    return css
end

------------------------------------------------------------------------------
-- 主题管理
------------------------------------------------------------------------------

--- 获取所有已加载的主题
-- @treturn table 主题列表
function XiYuanTheme:get_all_themes()
    local themes = {}
    for id, theme in pairs(self._themes) do
        table.insert(themes, {
            id = theme.id,
            name = theme.name,
            version = theme.version,
            type = theme.type,
            author = theme.author,
        })
    end
    return themes
end

--- 获取主题目录
-- @tparam string theme_id 主题 ID
-- @treturn string 主题目录路径
function XiYuanTheme:get_theme_path(theme_id)
    return XiYuanPaths.join(self._theme_dir, theme_id)
end

--- 检查主题是否存在
-- @tparam string theme_id 主题 ID
-- @treturn boolean 是否存在
function XiYuanTheme:theme_exists(theme_id)
    local theme_path = self:get_theme_path(theme_id)
    return XiYuanPaths.exists(theme_path)
end

--- 获取默认主题
-- @treturn table 默认主题
function XiYuanTheme:get_default_theme()
    return self:load_theme(DEFAULT_THEME)
end

--- 设置主题目录
-- @tparam string dir 主题目录
function XiYuanTheme:set_theme_dir(dir)
    self._theme_dir = dir
    -- 清空缓存
    self._themes = {}
    -- 重新加载当前主题
    self:_load_current_theme()
end

--- 获取当前主题 ID
-- @treturn string 主题 ID
function XiYuanTheme:get_current_theme_id()
    return self._current_theme
end

------------------------------------------------------------------------------
-- 事件系统
------------------------------------------------------------------------------

--- 事件处理器
local _event_handlers = {}

--- 注册事件处理器
-- @tparam string event 事件名称
-- @tparam function handler 处理器
function XiYuanTheme:on(event, handler)
    if not _event_handlers[event] then
        _event_handlers[event] = {}
    end
    table.insert(_event_handlers[event], handler)
end

--- 触发事件
-- @local
-- @tparam string event 事件名称
-- @param ... 参数
function XiYuanTheme:_emit(event, ...)
    local handlers = _event_handlers[event]
    if handlers then
        for _, handler in ipairs(handlers) do
            handler(...)
        end
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTheme
