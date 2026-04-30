--[[
test_theme.lua - XiYuan Theme Tests

汐源邮箱 - 潮汐之源，连接无限

测试主题系统核心功能。
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanTheme = require("xiyan.theme.XiYuanTheme")
local XiYuanThemeEditor = require("xiyan.theme.XiYuanThemeEditor")

local TestTheme = XiYuanTest.new("XiYuanTheme")

------------------------------------------------------------------------------
-- 辅助函数
------------------------------------------------------------------------------

local function create_test_theme_dir()
    return "./themes"
end

------------------------------------------------------------------------------
-- 测试用例 - 主题管理器
------------------------------------------------------------------------------

-- 测试主题管理器创建
TestTheme:test("new", function(t)
    local manager = XiYuanTheme.new()
    t:assert_not_nil(manager)
    t:assert_eq(manager:get_current_theme_id(), "moonlight")
end)

-- 测试主题类型常量
TestTheme:test("theme types", function(t)
    t:assert_eq(XiYuanTheme.TYPE.LIGHT, "light")
    t:assert_eq(XiYuanTheme.TYPE.DARK, "dark")
    t:assert_eq(XiYuanTheme.TYPE.AUTO, "auto")
end)

-- 测试加载主题
TestTheme:test("load theme", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local theme = manager:load_theme("moonlight")

    t:assert_not_nil(theme)
    t:assert_eq(theme.id, "moonlight")
    t:assert_eq(theme.name, "Moonlight")
    t:assert_eq(theme.type, "dark")
end)

-- 测试获取当前主题
TestTheme:test("get current theme", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local theme = manager:get_current_theme()

    t:assert_not_nil(theme)
end)

-- 测试应用主题
TestTheme:test("apply theme", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local ok, err = manager:apply_theme("moonlight")

    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_eq(manager:get_current_theme_id(), "moonlight")
end)

-- 测试加载不存在的主题
TestTheme:test("load nonexistent theme", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local theme, err = manager:load_theme("nonexistent-theme")

    t:assert_nil(theme)
    t:assert_not_nil(err)
end)

-- 测试主题是否存在
TestTheme:test("theme exists", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })

    t:assert_true(manager:theme_exists("moonlight"))
    t:assert_false(manager:theme_exists("nonexistent-theme"))
end)

-- 测试验证颜色值 - 十六进制
TestTheme:test("validate hex colors", function(t)
    local manager = XiYuanTheme.new()

    t:assert_true(manager:is_valid_color("#FFF"))
    t:assert_true(manager:is_valid_color("#FFFFFF"))
    t:assert_true(manager:is_valid_color("#4A90D9"))
end)

-- 测试验证颜色值 - 命名颜色
TestTheme:test("validate named colors", function(t)
    local manager = XiYuanTheme.new()

    t:assert_true(manager:is_valid_color("black"))
    t:assert_true(manager:is_valid_color("white"))
    t:assert_true(manager:is_valid_color("red"))
    t:assert_true(manager:is_valid_color("transparent"))
end)

-- 测试验证颜色值 - 无效
TestTheme:test("validate invalid colors", function(t)
    local manager = XiYuanTheme.new()

    t:assert_false(manager:is_valid_color("#GGG"))
    t:assert_false(manager:is_valid_color("notacolor"))
    t:assert_false(manager:is_valid_color(nil))
end)

-- 测试获取 CSS 变量
TestTheme:test("get css variables", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    manager:apply_theme("moonlight")
    local vars = manager:get_css_variables()

    t:assert_not_nil(vars)
    t:assert_true(type(vars) == "table")
end)

-- 测试生成 CSS
TestTheme:test("generate css", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    manager:apply_theme("moonlight")
    local css = manager:generate_css()

    t:assert_not_nil(css)
    t:assert_true(css:match(":root") ~= nil)
    t:assert_true(css:match("%-%-") ~= nil)
end)

-- 测试获取所有主题
TestTheme:test("get all themes", function(t)
    local manager = XiYuanTheme.new({ theme_dir = create_test_theme_dir() })
    local themes = manager:get_all_themes()

    t:assert_not_nil(themes)
    t:assert_true(#themes > 0)
end)

-- 测试获取主题路径
TestTheme:test("get theme path", function(t)
    local manager = XiYuanTheme.new({ theme_dir = "./themes" })
    local path = manager:get_theme_path("moonlight")

    t:assert_eq(path, "./themes/moonlight")
end)

-- 测试设置主题目录
TestTheme:test("set theme dir", function(t)
    local manager = XiYuanTheme.new()
    manager:set_theme_dir("./themes")
    t:assert_not_nil(manager)
end)

------------------------------------------------------------------------------
-- 测试用例 - 主题编辑器
------------------------------------------------------------------------------

-- 测试主题编辑器创建
TestTheme:test("editor new", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    t:assert_not_nil(editor)
end)

-- 测试创建主题
TestTheme:test("create theme", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local theme, err = editor:create_theme({
        id = "test-theme",
        name = "Test Theme",
        type = XiYuanTheme.TYPE.DARK,
    })

    t:assert_not_nil(theme)
    t:assert_nil(err)
    t:assert_eq(theme.id, "test-theme")
    t:assert_eq(theme.name, "Test Theme")
    t:assert_eq(theme.type, "dark")
end)

-- 测试创建主题 - 缺少 ID
TestTheme:test("create theme without id", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local theme, err = editor:create_theme({
        name = "Test Theme",
    })

    t:assert_nil(theme)
    t:assert_not_nil(err)
end)

-- 测试创建主题 - 缺少名称
TestTheme:test("create theme without name", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local theme, err = editor:create_theme({
        id = "test-theme",
    })

    t:assert_nil(theme)
    t:assert_not_nil(err)
end)

-- 测试新主题并开始编辑
TestTheme:test("new theme and start editing", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local ok, err = editor:new_theme({
        id = "new-theme",
        name = "New Theme",
    })

    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_true(editor:is_dirty())

    local theme = editor:get_editing_theme()
    t:assert_eq(theme.id, "new-theme")
end)

-- 测试开始编辑现有主题
TestTheme:test("start editing existing theme", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local ok, err = editor:start_editing("moonlight")

    t:assert_true(ok)
    t:assert_nil(err)
    t:assert_false(editor:is_dirty())
end)

-- 测试设置颜色
TestTheme:test("set color", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_color("primary", "#FF0000")
    t:assert_true(ok)
    t:assert_true(editor:is_dirty())

    local theme = editor:get_editing_theme()
    t:assert_eq(theme.colors.primary, "#FF0000")
end)

-- 测试设置无效颜色
TestTheme:test("set invalid color", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_color("primary", "#GGG")
    t:assert_false(ok)
end)

-- 测试设置字体
TestTheme:test("set font", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_font("ui", "Arial, sans-serif")
    t:assert_true(ok)

    local theme = editor:get_editing_theme()
    t:assert_eq(theme.fonts.ui, "Arial, sans-serif")
end)

-- 测试设置效果
TestTheme:test("set effect", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:set_effect("animations", false)
    t:assert_true(ok)

    local theme = editor:get_editing_theme()
    t:assert_false(theme.effects.animations)
end)

-- 测试撤销
TestTheme:test("undo", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    -- 初始颜色
    editor:set_color("primary", "#FF0000")
    editor:undo()

    local theme = editor:get_editing_theme()
    t:assert_eq(theme.colors.primary, "#4A90D9")
end)

-- 测试重做
TestTheme:test("redo", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    -- 修改并撤销
    editor:set_color("primary", "#FF0000")
    editor:undo()
    editor:redo()

    local theme = editor:get_editing_theme()
    t:assert_eq(theme.colors.primary, "#FF0000")
end)

-- 测试应用预设
TestTheme:test("apply preset", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local ok = editor:apply_preset("ocean")
    t:assert_true(ok)

    local theme = editor:get_editing_theme()
    t:assert_eq(theme.colors.primary, "#4A90D9")
end)

-- 测试获取预设
TestTheme:test("get presets", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    local presets = editor:get_presets()

    t:assert_not_nil(presets)
    t:assert_true(#presets > 0)
end)

-- 测试导出 TOML
TestTheme:test("export toml", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({
        id = "test-theme",
        name = "Test Theme",
    })

    local toml = editor:export_toml()
    t:assert_not_nil(toml)
    t:assert_true(toml:match("%[theme%]") ~= nil)
    t:assert_true(toml:match('id = "test-theme"') ~= nil)
    t:assert_true(toml:match('name = "Test Theme"') ~= nil)
end)

-- 测试导出 JSON
TestTheme:test("export json", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({
        id = "test-theme",
        name = "Test Theme",
    })

    local json = editor:export_json()
    t:assert_not_nil(json)
    t:assert_true(json:match('"id"') ~= nil)
    t:assert_true(json:match('"name"') ~= nil)
end)

-- 测试验证主题
TestTheme:test("validate", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({
        id = "test-theme",
        name = "Test Theme",
    })

    local ok, err = editor:validate()
    t:assert_true(ok)
    t:assert_nil(err)
end)

-- 测试停止编辑
TestTheme:test("stop editing", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    editor:stop_editing()
    t:assert_nil(editor:get_editing_theme())
end)

-- 测试获取预览
TestTheme:test("get preview", function(t)
    local editor = XiYuanThemeEditor.new({ theme_dir = create_test_theme_dir() })
    editor:new_theme({ id = "test", name = "Test" })

    local preview = editor:get_preview()
    t:assert_not_nil(preview)
    t:assert_not_nil(preview.css)
    t:assert_not_nil(preview.theme)
end)

return TestTheme
