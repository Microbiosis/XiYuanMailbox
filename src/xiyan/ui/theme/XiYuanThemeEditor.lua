--[[
XiYuanThemeEditor.lua - XiYuan Mailbox 主题编辑器

汐源邮箱 - 潮汐之源，连接无限

主题编辑器 API，提供主题的创建、编辑、验证和导出功能。
]]

local XiYuanTheme = require("xiyan.ui.theme.XiYuanTheme")
local XiYuanPaths = require("xiyan.core.XiYuanPaths")

local XiYuanThemeEditor = {}
XiYuanThemeEditor.__index = XiYuanThemeEditor

-- 默认颜色调色板
XiYuanThemeEditor.PALETTE = {
    -- 主色调
    primary = {
        blue = "#4A90D9",
        cyan = "#17A2B8",
        teal = "#20C997",
        green = "#28A745",
        yellow = "#FFC107",
        orange = "#FD7E14",
        red = "#DC3545",
        pink = "#E83E8C",
        purple = "#6F42C1",
        indigo = "#6610F2",
    },
    -- 暗色
    dark = {
        bg = "#1a1a2e",
        bg_secondary = "#16213e",
        surface = "#0f3460",
        border = "#2d3a4f",
    },
    -- 浅色
    light = {
        bg = "#FFFFFF",
        bg_secondary = "#F8F9FA",
        surface = "#E9ECEF",
        border = "#DEE2E6",
    },
    -- 文字
    text = {
        primary = "#eaeaea",
        secondary = "#b0b0b0",
        muted = "#6c757d",
        inverse = "#1a1a2e",
    },
}

-- 预设尺寸
XiYuanThemeEditor.SIZES = {
    xs = "4px",
    sm = "8px",
    md = "12px",
    lg = "16px",
    xl = "24px",
    xxl = "32px",
}

-- 预设圆角
XiYuanThemeEditor.BORDER_RADIUS = {
    none = "0px",
    sm = "4px",
    md = "8px",
    lg = "12px",
    xl = "16px",
    full = "9999px",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建主题编辑器实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @tparam string options.theme_dir 主题目录 @en Create new instance
-- @treturn XiYuanThemeEditor 主题编辑器实例 @en Create new instance
function XiYuanThemeEditor.new(options)
    local self = setmetatable({}, XiYuanThemeEditor)

    options = options or {}

    -- 主题管理器
    self._theme_manager = XiYuanTheme.new({
        theme_dir = options.theme_dir or "./themes",
    })

    -- 编辑状态
    self._editing_theme = nil
    self._is_dirty = false
    self._history = {}
    self._history_index = -1

    return self
end

------------------------------------------------------------------------------
-- 主题创建
------------------------------------------------------------------------------

--- 创建新主题
-- @tparam table config 主题配置
-- @tparam string config.id 主题 ID
-- @tparam string config.name 主题名称
-- @tparam string config.type 主题类型 (light/dark)
-- @tparam[opt] string config.parent 父主题 ID
-- @treturn table|nil, string 主题数据和错误信息
function XiYuanThemeEditor:create_theme(config)
    -- 验证配置
    if not config.id or config.id == "" then
        return nil, "Theme ID is required"
    end

    if not config.name or config.name == "" then
        return nil, "Theme name is required"
    end

    -- 创建主题数据
    local theme = {
        meta = {
            name = config.id,
            type = config.type or XiYuanTheme.TYPE.DARK,
        },
        id = config.id,
        name = config.name,
        version = config.version or "1.0.0",
        description = config.description or "",
        author = config.author or "",
        type = config.type or XiYuanTheme.TYPE.DARK,
        parent = config.parent,

        colors = {
            primary = config.primary_color or "#4A90D9",
            background = config.background_color or "#1a1a2e",
            foreground = config.foreground_color or "#eaeaea",
            accent = config.accent_color or "#F4A261",
            success = "#28A745",
            warning = "#FFC107",
            error = "#DC3545",
            info = "#17A2B8",
        },

        fonts = {
            ui = config.ui_font or "Inter, -apple-system, sans-serif",
            mono = config.mono_font or "JetBrains Mono, Consolas, monospace",
        },

        effects = {
            animations = true,
            blur = true,
            shadows = true,
        },

        sizes = {
            border_radius_sm = "4px",
            border_radius_md = "8px",
            border_radius_lg = "12px",
            spacing_xs = "4px",
            spacing_sm = "8px",
            spacing_md = "12px",
            spacing_lg = "16px",
            spacing_xl = "24px",
        },

        borders = {
            width = "1px",
            style = "solid",
        },
    }

    return theme
end

--- 开始编辑主题
-- @tparam string theme_id 主题 ID
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanThemeEditor:start_editing(theme_id)
    local theme, err = self._theme_manager:load_theme(theme_id)
    if not theme then
        return false, err
    end

    -- 深拷贝以编辑
    self._editing_theme = self:_deep_copy(theme)
    self._is_dirty = false

    -- 重置历史
    self._history = { self:_deep_copy(theme) }
    self._history_index = 1

    return true
end

--- 创建新主题并开始编辑
-- @tparam table config 主题配置
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanThemeEditor:new_theme(config)
    local theme, err = self:create_theme(config)
    if not theme then
        return false, err
    end

    self._editing_theme = theme
    self._is_dirty = true

    -- 重置历史
    self._history = { self:_deep_copy(theme) }
    self._history_index = 1

    return true
end

------------------------------------------------------------------------------
-- 主题修改
------------------------------------------------------------------------------

--- 设置颜色
-- @tparam string key 颜色键
-- @tparam string value 颜色值
-- @treturn boolean 是否成功
function XiYuanThemeEditor:set_color(key, value)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    -- 验证颜色
    if not self._theme_manager:is_valid_color(value) then
        return false, "Invalid color value"
    end

    self._editing_theme.colors = self._editing_theme.colors or {}
    self._editing_theme.colors[key] = value
    self._is_dirty = true

    self:_save_history()
    return true
end

--- 设置字体
-- @tparam string key 字体键
-- @tparam string value 字体值
-- @treturn boolean 是否成功
function XiYuanThemeEditor:set_font(key, value)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    self._editing_theme.fonts = self._editing_theme.fonts or {}
    self._editing_theme.fonts[key] = value
    self._is_dirty = true

    self:_save_history()
    return true
end

--- 设置效果
-- @tparam string key 效果键
-- @tparam boolean value 效果值
-- @treturn boolean 是否成功
function XiYuanThemeEditor:set_effect(key, value)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    self._editing_theme.effects = self._editing_theme.effects or {}
    self._editing_theme.effects[key] = value
    self._is_dirty = true

    self:_save_history()
    return true
end

--- 设置尺寸
-- @tparam string key 尺寸键
-- @tparam string value 尺寸值
-- @treturn boolean 是否成功
function XiYuanThemeEditor:set_size(key, value)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    self._editing_theme.sizes = self._editing_theme.sizes or {}
    self._editing_theme.sizes[key] = value
    self._is_dirty = true

    self:_save_history()
    return true
end

--- 批量设置颜色
-- @tparam table colors 颜色表
-- @treturn boolean 是否成功
function XiYuanThemeEditor:set_colors(colors)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    for key, value in pairs(colors) do
        if not self:set_color(key, value) then
            return false
        end
    end

    return true
end

--- 获取正在编辑的主题
-- @treturn table|nil 主题数据
function XiYuanThemeEditor:get_editing_theme()
    return self._editing_theme
end

--- 检查是否有未保存的更改
-- @treturn boolean 是否有更改
function XiYuanThemeEditor:is_dirty()
    return self._is_dirty
end

------------------------------------------------------------------------------
-- 历史记录
------------------------------------------------------------------------------

--- 保存历史
-- @local
function XiYuanThemeEditor:_save_history()
    -- 移除当前位置之后的历史
    for i = self._history_index + 1, #self._history do
        self._history[i] = nil
    end

    -- 添加新历史
    table.insert(self._history, self:_deep_copy(self._editing_theme))
    self._history_index = #self._history

    -- 限制历史长度
    if #self._history > 50 then
        table.remove(self._history, 1)
        self._history_index = self._history_index - 1
    end
end

--- 撤销
-- @treturn boolean 是否成功
function XiYuanThemeEditor:undo()
    if self._history_index <= 1 then
        return false, "Nothing to undo"
    end

    self._history_index = self._history_index - 1
    self._editing_theme = self:_deep_copy(self._history[self._history_index])
    return true
end

--- 重做
-- @treturn boolean 是否成功
function XiYuanThemeEditor:redo()
    if self._history_index >= #self._history then
        return false, "Nothing to redo"
    end

    self._history_index = self._history_index + 1
    self._editing_theme = self:_deep_copy(self._history[self._history_index])
    return true
end

--- 深拷贝
-- @local
-- @tparam table obj 对象
-- @treturn table 拷贝
function XiYuanThemeEditor:_deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = self:_deep_copy(v)
    end
    return copy
end

------------------------------------------------------------------------------
-- 主题保存和导出
------------------------------------------------------------------------------

--- 保存主题
-- @tparam[opt] string theme_id 主题 ID (覆盖当前编辑)
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanThemeEditor:save_theme(theme_id)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    local id = theme_id or self._editing_theme.id
    local theme_dir = self._theme_manager:get_theme_path(id)

    -- 创建目录
    XiYuanPaths.make_dir(theme_dir, true)

    -- 生成 TOML 内容
    local content = self:_generate_toml(self._editing_theme)

    -- 写入文件
    local path = XiYuanPaths.join(theme_dir, "theme.toml")
    local file, err = io.open(path, "w")
    if not file then
        return false, err
    end

    file:write(content)
    file:close()

    self._is_dirty = false
    return true
end

--- 导出主题为 JSON
-- @treturn string JSON 字符串
function XiYuanThemeEditor:export_json()
    if not self._editing_theme then
        return nil, "No theme being edited"
    end

    local json = self:_to_json(self._editing_theme)
    return json
end

--- 导出主题为 TOML
-- @treturn string TOML 字符串
function XiYuanThemeEditor:export_toml()
    if not self._editing_theme then
        return nil, "No theme being edited"
    end

    return self:_generate_toml(self._editing_theme)
end

--- 生成 TOML 内容
-- @local
-- @tparam table theme 主题数据
-- @treturn string TOML 字符串
function XiYuanThemeEditor:_generate_toml(theme)
    local lines = {}

    -- 主题元数据
    table.insert(lines, "[theme]")
    table.insert(lines, 'id = "' .. (theme.id or "") .. '"')
    table.insert(lines, 'name = "' .. (theme.name or "") .. '"')
    table.insert(lines, 'version = "' .. (theme.version or "1.0.0") .. '"')
    if theme.description and theme.description ~= "" then
        table.insert(lines, 'description = "' .. theme.description .. '"')
    end
    if theme.author and theme.author ~= "" then
        table.insert(lines, 'author = "' .. theme.author .. '"')
    end
    table.insert(lines, 'type = "' .. (theme.type or "dark") .. '"')
    if theme.parent and theme.parent ~= "" then
        table.insert(lines, 'parent = "' .. theme.parent .. '"')
    end
    table.insert(lines, "")

    -- 颜色
    if theme.colors then
        table.insert(lines, "[colors]")
        for k, v in pairs(theme.colors) do
            table.insert(lines, k .. ' = "' .. v .. '"')
        end
        table.insert(lines, "")
    end

    -- 字体
    if theme.fonts then
        table.insert(lines, "[fonts]")
        for k, v in pairs(theme.fonts) do
            table.insert(lines, k .. ' = "' .. v .. '"')
        end
        table.insert(lines, "")
    end

    -- 效果
    if theme.effects then
        table.insert(lines, "[effects]")
        for k, v in pairs(theme.effects) do
            if type(v) == "boolean" then
                table.insert(lines, k .. " = " .. tostring(v))
            else
                table.insert(lines, k .. ' = "' .. tostring(v) .. '"')
            end
        end
        table.insert(lines, "")
    end

    -- 尺寸
    if theme.sizes then
        table.insert(lines, "[sizes]")
        for k, v in pairs(theme.sizes) do
            table.insert(lines, k .. ' = "' .. v .. '"')
        end
        table.insert(lines, "")
    end

    -- 边框
    if theme.borders then
        table.insert(lines, "[borders]")
        for k, v in pairs(theme.borders) do
            if type(v) == "string" then
                table.insert(lines, k .. ' = "' .. v .. '"')
            else
                table.insert(lines, k .. " = " .. tostring(v))
            end
        end
    end

    return table.concat(lines, "\n")
end

--- 转换为 JSON (简化实现)
-- @local
-- @tparam table obj 对象
-- @treturn string JSON 字符串
function XiYuanThemeEditor:_to_json(obj)
    local function escape(s)
        return (s:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\t', '\\t'))
    end

    local function format(v)
        if type(v) == "string" then
            return '"' .. escape(v) .. '"'
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "table" then
            local items = {}
            local is_array = #v > 0 or next(v) == nil
            for i, item in ipairs(v) do
                table.insert(items, format(item))
            end
            for k, item in pairs(v) do
                if type(k) == "string" and (not is_array or i == nil) then
                    -- 已经是数组中的元素了
                end
            end
            if is_array then
                return "[" .. table.concat(items, ",") .. "]"
            else
                local pairs_items = {}
                for kk, vv in pairs(v) do
                    if type(kk) == "string" then
                        table.insert(pairs_items, '"' .. escape(kk) .. '":' .. format(vv))
                    end
                end
                return "{" .. table.concat(pairs_items, ",") .. "}"
            end
        else
            return "null"
        end
    end

    return format(obj)
end

------------------------------------------------------------------------------
-- 主题验证 @en Validate
------------------------------------------------------------------------------ @en Validate

--- 验证编辑中的主题 @en Validate
-- @treturn boolean, string 验证结果和错误信息 @en Validate
function XiYuanThemeEditor:validate()
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    return self._theme_manager:validate_theme(self._editing_theme)
end

--- 获取验证预览
-- @treturn table 预览数据
function XiYuanThemeEditor:get_preview()
    if not self._editing_theme then
        return nil
    end

    return {
        css_variables = self._theme_manager:get_css_variables(),
        css = self._theme_manager:generate_css(),
        theme = self._editing_theme,
    }
end

------------------------------------------------------------------------------
-- 预设主题
------------------------------------------------------------------------------

--- 应用预设颜色方案
-- @tparam string preset 预设名称
-- @treturn boolean 是否成功
function XiYuanThemeEditor:apply_preset(preset)
    if not self._editing_theme then
        return false, "No theme being edited"
    end

    local presets = {
        ocean = {
            primary = "#4A90D9",
            background = "#1a1a2e",
            foreground = "#eaeaea",
            accent = "#F4A261",
        },
        forest = {
            primary = "#2D6A4F",
            background = "#1B2F1B",
            foreground = "#E8F5E9",
            accent = "#95D5B2",
        },
        sunset = {
            primary = "#E63946",
            background = "#2B2D42",
            foreground = "#EDF2F4",
            accent = "#F4A261",
        },
        aurora = {
            primary = "#8ECAE6",
            background = "#023047",
            foreground = "#FFFCF2",
            accent = "#219EBC",
        },
        moonlight = {
            primary = "#4A90D9",
            background = "#1a1a2e",
            foreground = "#eaeaea",
            accent = "#F4A261",
        },
    }

    local colors = presets[preset]
    if not colors then
        return false, "Unknown preset: " .. preset
    end

    for key, value in pairs(colors) do
        self._editing_theme.colors[key] = value
    end

    self._is_dirty = true
    self:_save_history()
    return true
end

--- 获取可用预设
-- @treturn table 预设列表
function XiYuanThemeEditor:get_presets()
    return {
        { id = "ocean", name = "Ocean", description = "蓝色海洋风格" },
        { id = "forest", name = "Forest", description = "森林绿色风格" },
        { id = "sunset", name = "Sunset", description = "日落红色风格" },
        { id = "aurora", name = "Aurora", description = "极光蓝白色风格" },
    }
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 获取主题管理器
-- @treturn XiYuanTheme 主题管理器
function XiYuanThemeEditor:get_theme_manager()
    return self._theme_manager
end

--- 停止编辑
function XiYuanThemeEditor:stop_editing()
    self._editing_theme = nil
    self._is_dirty = false
    self._history = {}
    self._history_index = -1
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanThemeEditor
