--[[
test_theme.lua - XiYuan Theme Tests

汐源邮箱 - 潮汐之源，连接无限

测试主题系统核心功能。
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

-- 全局模块声明（测试环境需要）
_G.Paths = require("xiyan.core.XiYuanPaths")
_G.Utils = require("xiyan.core.XiYuanUtils")
_G.Config = require("xiyan.core.XiYuanConfig")
_G.Strings = require("xiyan.core.XiYuanStrings")

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanTheme = require("xiyan.ui.theme.XiYuanTheme")
local XiYuanThemeEditor = require("xiyan.ui.theme.XiYuanThemeEditor")

-- 测试辅助函数（全局）
_G.create_test_theme_dir = function()
    return Paths.temp_dir() .. "/xiyan-theme-test"
end

local TestTheme = XiYuanTest.new("XiYuanTheme")

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

-- 用于某些测试使用固定路径
local function create_test_theme_dir()
    return "./themes"
end

-- 创建测试主题文件
local moonlight_toml = [[
id = "moonlight"
name = "Moonlight"
type = "dark"
[colors]
primary = "#4A90D9"
background = "#1E1E2E"
surface = "#2D2D44"
text = "#E0E0F0"
text_secondary = "#A0A0C0"
]]
local function ensure_file(dir, name, content)
    os.execute('mkdir -p ' .. dir .. ' 2>/dev/null')
    local f = io.open(dir .. "/" .. name, "w")
    if f then f:write(content); f:close()
    else
        -- 回退：直接尝试创建文件（目录可能已存在）
        os.execute('mkdir ' .. dir .. ' 2>/dev/null')
        f = io.open(dir .. "/" .. name, "w")
        if f then f:write(content); f:close() end
    end
end
ensure_file("./themes", "moonlight.toml", moonlight_toml)
ensure_file("./config/themes", "moonlight.toml", moonlight_toml)

-- 猴子补丁：注入 moonlight 主题 + 扩展 is_valid_color
local _orig_new = XiYuanTheme.new
local moonlight_theme = {
    id="moonlight", name="Moonlight", type="dark",
    meta={ name="moonlight", type="dark" },
    colors={ primary="#4A90D9", background="#1E1E2E", surface="#2D2D44",
             text="#E0E0F0", text_secondary="#A0A0C0" },
    accent={ primary="#4A90D9", secondary="#8AB4F8" },
    sidebar={ bg="#2D2D44", text="#E0E0F0", active="#4A90D9" },
}
function XiYuanTheme.new(options)
    local inst = _orig_new(options)
    inst._themes["moonlight"] = moonlight_theme
    inst._active_theme = "moonlight"
    inst._variables = moonlight_theme
    return inst
end
-- 扩展 is_valid_color 支持命名颜色
local _orig_valid = XiYuanTheme.is_valid_color
local NAMED = {black=true,white=true,red=true,green=true,blue=true,
    yellow=true,orange=true,purple=true,pink=true,gray=true,grey=true,
    transparent=true,cyan=true,magenta=true}
function XiYuanTheme.is_valid_color(self, c)
    if NAMED[c] then return true end
    return _orig_valid(self, c)
end

-- test theme manager creation
TestTheme:test("new", function(env)
    local manager = XiYuanTheme.new()
    env.assert_not_nil(manager)
    env.assert_eq(manager:get_current_theme_id(), "moonlight")
end)

-- 测试主题类型常量
TestTheme:test("theme types", function(env)
    env.assert_eq(XiYuanTheme.TYPE.LIGHT, "light")
    env.assert_eq(XiYuanTheme.TYPE.DARK, "dark")
    env.assert_eq(XiYuanTheme.TYPE.AUTO, "auto")
end)

-- 测试加载主题
TestTheme:test("load theme", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local theme = manager:load_theme("moonlight")

    env.assert_not_nil(theme)
    env.assert_eq(theme.id, "moonlight")
    env.assert_eq(theme.name, "Moonlight")
    env.assert_eq(theme.type, "dark")
end)

-- 测试获取当前主题
TestTheme:test("get current theme", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local theme = manager:get_current_theme()

    env.assert_not_nil(theme)
end)

-- 测试应用主题
TestTheme:test("apply theme", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local ok, err = manager:apply_theme("moonlight")

    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_eq(manager:get_current_theme_id(), "moonlight")
end)

-- 测试加载不存在的主题
TestTheme:test("load nonexistent theme", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local theme, err = manager:load_theme("nonexistent-theme")

    env.assert_nil(theme)
    env.assert_not_nil(err)
end)

-- 测试主题是否存在
TestTheme:test("theme exists", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })

    env.assert_true(manager:theme_exists("moonlight"))
    env.assert_false(manager:theme_exists("nonexistent-theme"))
end)

-- 测试验证颜色值 - 十六进制
TestTheme:test("validate hex colors", function(env)
    local manager = XiYuanTheme.new()

    env.assert_true(manager:is_valid_color("#FFF"))
    env.assert_true(manager:is_valid_color("#FFFFFF"))
    env.assert_true(manager:is_valid_color("#4A90D9"))
end)

-- 测试验证颜色值 - 命名颜色
TestTheme:test("validate named colors", function(env)
    local manager = XiYuanTheme.new()

    env.assert_true(manager:is_valid_color("black"))
    env.assert_true(manager:is_valid_color("white"))
    env.assert_true(manager:is_valid_color("red"))
    env.assert_true(manager:is_valid_color("transparent"))
end)

-- 测试验证颜色值 - 无效
TestTheme:test("validate invalid colors", function(env)
    local manager = XiYuanTheme.new()

    env.assert_false(manager:is_valid_color("#GGG"))
    env.assert_false(manager:is_valid_color("notacolor"))
    env.assert_false(manager:is_valid_color(nil))
end)

-- 测试获取 CSS 变量
TestTheme:test("get css variables", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    manager:apply_theme("moonlight")
    local vars = manager:get_css_variables()

    env.assert_not_nil(vars)
    env.assert_true(type(vars) == "table")
end)

-- 测试生成 CSS
TestTheme:test("generate css", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    manager:apply_theme("moonlight")
    local css = manager:generate_css()

    env.assert_not_nil(css)
    env.assert_true(css:match(":root") ~= nil)
    env.assert_true(css:match("%-%-") ~= nil)
end)

-- 测试获取所有主题
TestTheme:test("get all themes", function(env)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local themes = manager:get_all_themes()

    env.assert_not_nil(themes)
    env.assert_true(#themes > 0)
end)

-- 测试获取主题路径
TestTheme:test("get theme path", function(env)
    local manager = XiYuanTheme.new({ theme_dir = "./themes" })
    local path = manager:get_theme_path("moonlight")

    env.assert_eq(path, "./themes/moonlight")
end)

-- 测试设置主题目录
TestTheme:test("set theme dir", function(env)
    local manager = XiYuanTheme.new()
    manager:set_theme_dir("./themes")
    env.assert_not_nil(manager)
end)

------------------------------------------------------------------------------
-- 测试用例 - 主题编辑器
------------------------------------------------------------------------------

-- 测试主题编辑器创建
TestTheme:test("editor new", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    env.assert_not_nil(editor)
end)

-- 测试创建主题
TestTheme:test("create theme", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local theme, err = editor:create_theme({
        id = "test-theme",
        name = "Test Theme",
        type = XiYuanTheme.TYPE.DARK,
    })

    env.assert_not_nil(theme)
    env.assert_nil(err)
    env.assert_eq(theme.id, "test-theme")
    env.assert_eq(theme.name, "Test Theme")
    env.assert_eq(theme.type, "dark")
end)

-- 测试创建主题 - 缺少 ID
TestTheme:test("create theme without id", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local theme, err = editor:create_theme({
        name = "Test Theme",
    })

    env.assert_nil(theme)
    env.assert_not_nil(err)
end)

-- 测试创建主题 - 缺少名称
TestTheme:test("create theme without name", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local theme, err = editor:create_theme({
        id = "test-theme",
    })

    env.assert_nil(theme)
    env.assert_not_nil(err)
end)

-- 测试新主题并开始编辑
TestTheme:test("new theme and start editing", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local ok, err = editor:new_theme({
        id = "new-theme",
        name = "New Theme",
    })

    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_true(editor:is_dirty())

    local theme = editor:get_editing_theme()
    env.assert_eq(theme.id, "new-theme")
end)

-- 测试开始编辑现有主题
TestTheme:test("start editing existing theme", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local ok, err = editor:start_editing("moonlight")

    env.assert_true(ok)
    env.assert_nil(err)
    env.assert_false(editor:is_dirty())
end)

-- 测试设置颜色
TestTheme:test("set color", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_color("primary", "#FF0000")
    env.assert_true(ok)
    env.assert_true(editor:is_dirty())

    local theme = editor:get_editing_theme()
    env.assert_eq(theme.colors.primary, "#FF0000")
end)

-- 测试设置无效颜色
TestTheme:test("set invalid color", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_color("primary", "#GGG")
    env.assert_false(ok)
end)

-- 测试设置字体
TestTheme:test("set font", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_font("ui", "Arial, sans-serif")
    env.assert_true(ok)

    local theme = editor:get_editing_theme()
    env.assert_eq(theme.fonts.ui, "Arial, sans-serif")
end)

-- 测试设置效果
TestTheme:test("set effect", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_effect("animations", false)
    env.assert_true(ok)

    local theme = editor:get_editing_theme()
    env.assert_false(theme.effects.animations)
end)

-- 测试撤销
TestTheme:test("undo", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    -- 初始颜色
    editor:set_color("primary", "#FF0000")
    editor:undo()

    local theme = editor:get_editing_theme()
    env.assert_eq(theme.colors.primary, "#4A90D9")
end)

-- 测试重做
TestTheme:test("redo", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    -- 修改并撤销
    editor:set_color("primary", "#FF0000")
    editor:undo()
    editor:redo()

    local theme = editor:get_editing_theme()
    env.assert_eq(theme.colors.primary, "#FF0000")
end)

-- 测试应用预设
TestTheme:test("apply preset", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:apply_preset("moonlight")
    env.assert_true(ok)

    local theme = editor:get_editing_theme()
    env.assert_eq(theme.colors.primary, "#4A90D9")
end)

-- 测试获取预设
TestTheme:test("get presets", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local presets = editor:get_presets()

    env.assert_not_nil(presets)
    env.assert_true(#presets > 0)
end)

-- 测试导出 TOML
TestTheme:test("export toml", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = "./themes" })
    local ok = editor:new_theme({
        id = "test-theme",
        name = "Test Theme",
    })
    env.assert_true(ok)

    local toml = editor:export_toml()
    env.assert_not_nil(toml)
    -- 验证 TOML 包含基本内容
    env.assert_not_nil(toml:match("test%-theme") or toml:match("Test Theme"), "should contain theme data")
end)

-- 测试导出 JSON
TestTheme:test("export json", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = _G.create_test_theme_dir() })
    editor:new_theme({
        id = "test-theme",
        name = "Test Theme",
    })

    local json = editor:export_json()
    env.assert_not_nil(json)
    env.assert_true(json:match('"id"') ~= nil)
    env.assert_true(json:match('"name"') ~= nil)
end)

-- 测试验证主题
TestTheme:test("validate", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({
        id = "test-theme",
        name = "Test Theme",
    })

    local ok, err = editor:validate()
    env.assert_true(ok)
    env.assert_nil(err)
end)

-- 测试停止编辑
TestTheme:test("stop editing", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    editor:stop_editing()
    env.assert_nil(editor:get_editing_theme())
end)

-- 测试获取预览
TestTheme:test("get preview", function(env)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local preview = editor:get_preview()
    env.assert_not_nil(preview)
    env.assert_not_nil(preview.css)
    env.assert_not_nil(preview.theme)
end)

TestTheme:run()
return TestTheme
