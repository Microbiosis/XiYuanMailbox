--[[
compat.lua - XiYuan Mailbox 跨平台兼容性测试

汐源邮箱 - 潮汐之源，连接无限

测试库在不同平台和 Lua 版本上的兼容性。
]]

package.path = package.path .. ";./src/?.lua;./src/?/init.lua"

local Test = require("xiyan.test.XiYuanTest")
local TestRunner = Test.new({ verbose = true })

------------------------------------------------------------------------------
-- 兼容性测试报告
------------------------------------------------------------------------------

local CompatReport = {
    platform = nil,
    lua_version = nil,
    features = {},
    issues = {},
}

function CompatReport:add_feature(name, supported)
    self.features[name] = supported
end

function CompatReport:add_issue(name, details)
    table.insert(self.issues, { name = name, details = details })
end

function CompatReport:summary()
    print("\n========================================")
    print("  平台兼容性报告")
    print("========================================")
    print()
    print("平台: " .. (self.platform or "unknown"))
    print("Lua:  " .. (self.lua_version or _VERSION))
    print()
    print("功能支持:")
    for name, supported in pairs(self.features) do
        local status = supported and "✓" or "✗"
        print(string.format("  %s %s", status, name))
    end
    print()

    if #self.issues > 0 then
        print("发现的问题:")
        for _, issue in ipairs(self.issues) do
            print(string.format("  ✗ %s: %s", issue.name, issue.details))
        end
        print()
    end

    local supported_count = 0
    for _ in pairs(self.features) do
        supported_count = supported_count + 1
    end
    print(string.format("兼容性: %d/%d 功能正常",
        supported_count, supported_count + #self.issues))
    print("========================================")
end

local report = CompatReport.new()

------------------------------------------------------------------------------
-- 检测平台
------------------------------------------------------------------------------

local function detect_platform()
    local os_name = jit and jit.os or "Unknown"

    local platform
    if os_name == "Windows" then
        platform = "Windows"
    elseif os_name == "OSX" then
        platform = "macOS"
    elseif os_name == "Linux" then
        platform = "Linux"
    else
        platform = os_name
    end

    report.platform = platform
    return platform
end

local function detect_lua_version()
    local version = _VERSION
    report.lua_version = version
    return version
end

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

TestRunner:suite("跨平台兼容性测试", function()

    ------------------------------------------------------------------------------
    -- 平台检测测试
    ------------------------------------------------------------------------------

    TestRunner:test("平台检测", function(env)
        local platform = detect_platform()
        print("\n检测到的平台: " .. platform)

        local Paths = require("xiyan.core").Paths
        local os = Paths.get_os()

        print("Paths.get_os(): " .. os)

        env.assert_true(os == "windows" or os == "macos" or os == "linux" or os == "unix")
        report:add_feature("平台检测", true)
    end)

    ------------------------------------------------------------------------------
    -- 路径分隔符测试
    ------------------------------------------------------------------------------

    TestRunner:test("路径分隔符", function(env)
        local Paths = require("xiyan.core").Paths

        local sep = Paths.normalize_sep()
        print("\n路径分隔符: " .. sep)

        -- 验证分隔符是 / 或 \
        env.assert_true(sep == "/" or sep == "\\")

        -- 测试路径转换
        local forward = Paths.to_forward_slash("a\\b\\c")
        print("转换后: " .. forward)

        env.assert_true(forward:find("/") ~= nil)
        report:add_feature("路径分隔符处理", true)
    end)

    ------------------------------------------------------------------------------
    -- 用户目录测试
    ------------------------------------------------------------------------------

    TestRunner:test("用户目录", function(env)
        local Paths = require("xiyan.core").Paths

        local home = Paths.home()
        print("\n用户目录: " .. (home or "nil"))

        if home then
            env.assert_true(Paths.is_absolute(home))
            env.assert_true(Paths.exists(home))
        end

        local config = Paths.config_dir()
        print("配置目录: " .. (config or "nil"))

        local data = Paths.data_dir()
        print("数据目录: " .. (data or "nil"))

        report:add_feature("用户目录检测", home ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- 文件操作测试
    ------------------------------------------------------------------------------

    TestRunner:test("文件操作", function(env)
        local Paths = require("xiyan.core").Paths
        local Utils = require("xiyan.core").Utils

        -- 测试临时文件
        local temp_file = Paths.temp_file()
        print("\n临时文件: " .. (temp_file or "nil"))

        if temp_file then
            -- 写入测试
            local ok = Utils.file_write(temp_file, "test content")
            env.assert_true(ok)

            -- 读取测试
            local content = Utils.file_read(temp_file)
            env.assert_eq(content, "test content")

            -- 删除测试
            local deleted = Utils.file_delete(temp_file)
            env.assert_true(deleted or not Paths.exists(temp_file))
        end

        report:add_feature("文件操作", temp_file ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- 目录操作测试
    ------------------------------------------------------------------------------

    TestRunner:test("目录操作", function(env)
        local Paths = require("xiyan.core").Paths

        local temp_dir = Paths.make_temp_dir()
        print("\n临时目录: " .. (temp_dir or "nil"))

        if temp_dir then
            env.assert_true(Paths.is_dir(temp_dir))

            -- 创建子目录
            local subdir = Paths.join(temp_dir, "subdir")
            local created = Paths.mkdir(subdir)
            env.assert_true(created or Paths.is_dir(subdir))

            -- 清理
            Paths.rmdir(subdir)
            Paths.rmdir(temp_dir)
        end

        report:add_feature("目录操作", temp_dir ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- 环境变量测试
    ------------------------------------------------------------------------------

    TestRunner:test("环境变量", function(env)
        local Paths = require("xiyan.core").Paths

        -- 设置测试环境变量
        os.setenv("XIYUAN_TEST_VAR", "test_value")

        local expanded = Paths.expand_env("$XIYUAN_TEST_VAR/path")
        print("\n展开结果: " .. (expanded or "nil"))

        env.assert_true(expanded ~= nil)
        env.assert_true(expanded:find("test_value") ~= nil)

        -- 清理
        os.setenv("XIYUAN_TEST_VAR", nil)

        report:add_feature("环境变量展开", true)
    end)

    ------------------------------------------------------------------------------
    -- 网络路径测试
    ------------------------------------------------------------------------------

    TestRunner:test("网络路径", function(env)
        local Paths = require("xiyan.core").Paths

        -- 测试 UNC 路径 (Windows)
        local unc_path = "\\\\server\\share\\file"
        local normalized = Paths.normalize(unc_path)
        print("\nUNC 路径: " .. normalized)

        -- 测试 URL
        local url_path = "https://example.com/path"
        env.assert_false(Paths.is_absolute(url_path))

        report:add_feature("网络路径", true)
    end)

    ------------------------------------------------------------------------------
    -- Unicode 支持测试
    ------------------------------------------------------------------------------

    TestRunner:test("Unicode 支持", function(env)
        local Strings = require("xiyan.core").Strings

        -- 测试中文字符
        local chinese = "你好，世界！汐源邮箱"
        print("\n测试字符串: " .. chinese)

        local trimmed = Strings.trim("  " .. chinese .. "  ")
        env.assert_eq(trimmed, chinese)

        local len = Strings.char_count(chinese)
        print("字符数: " .. len)

        -- 日文
        local japanese = "こんにちは、汐源メール"
        local len_jp = Strings.char_count(japanese)
        print("日文字符数: " .. len_jp)

        report:add_feature("Unicode 支持", true)
    end)

    ------------------------------------------------------------------------------
    -- 行结束符测试
    ------------------------------------------------------------------------------

    TestRunner:test("行结束符处理", function(env)
        local Strings = require("xiyan.core").Strings

        local text_crlf = "line1\r\nline2\r\nline3"
        local text_lf = "line1\nline2\nline3"
        local text_cr = "line1\rline2\rline3"

        local lines_crlf = Strings.split(text_crlf, "\r\n")
        local lines_lf = Strings.split(text_lf, "\n")
        local lines_cr = Strings.split(text_cr, "\r")

        print("\nCRLF 行数: " .. #lines_crlf)
        print("LF 行数: " .. #lines_lf)
        print("CR 行数: " .. #lines_cr)

        env.assert_true(#lines_crlf >= 2)
        env.assert_true(#lines_lf >= 2)

        report:add_feature("行结束符处理", true)
    end)

    ------------------------------------------------------------------------------
    -- 换行符转换测试
    ------------------------------------------------------------------------------

    TestRunner:test("换行符转换", function(env)
        local Strings = require("xiyan.core").Strings

        -- HTML 换行符处理
        local html = "line1<br>line2<br/>line3"
        local normalized = Strings.replace(html, "<br%s*/?>", "\n")
        env.assert_true(normalized:find("\n") ~= nil)

        report:add_feature("换行符转换", true)
    end)

    ------------------------------------------------------------------------------
    -- 特殊文件名测试
    ------------------------------------------------------------------------------

    TestRunner:test("特殊文件名", function(env)
        local Paths = require("xiyan.core").Paths

        -- 隐藏文件
        local hidden = Paths.join(".", "hidden")
        print("\n隐藏文件路径: " .. hidden)
        env.assert_true(hidden:find("%.") ~= nil)

        -- 带空格的路径
        local spaces = Paths.join("path with spaces", "file name.txt")
        print("空格路径: " .. spaces)
        env.assert_true(spaces:find(" ") ~= nil)

        -- 带引号的路径
        local quotes = Paths.join('path"with"quotes', "file.txt")
        print("引号路径: " .. quotes)

        report:add_feature("特殊文件名", true)
    end)

    ------------------------------------------------------------------------------
    -- 大路径测试
    ------------------------------------------------------------------------------

    TestRunner:test("大路径处理", function(env)
        local Paths = require("xiyan.core").Paths

        -- 长路径 (> 260 字符 Windows 限制)
        local long_path = "a/"
        for i = 1, 50 do
            long_path = long_path .. "level" .. i .. "/"
        end
        long_path = long_path .. "file.txt"

        print("\n长路径长度: " .. #long_path)

        local normalized = Paths.normalize(long_path)
        env.assert_true(#normalized > 0)

        report:add_feature("长路径处理", true)
    end)

    ------------------------------------------------------------------------------
    -- Lua 版本特性测试
    ------------------------------------------------------------------------------

    TestRunner:test("Lua 版本特性", function(env)
        -- 检测 Lua 版本
        local version_match = _VERSION:match("Lua (%d+%.%d+)")
        local lua_version = tonumber(version_match) or 5.3

        print("\nLua 版本: " .. lua_version)

        -- 检测 Lua 5.4+ 特性
        if lua_version >= 5.4 then
            -- Lua 5.4 支持
            report:add_feature("Lua 5.4+ 特性", true)
        end

        -- 检测 LuaJIT
        if jit then
            print("LuaJIT: " .. jit.version)
            report:add_feature("LuaJIT", true)
        else
            report:add_feature("LuaJIT", false)
        end

        env.assert_true(lua_version >= 5.1)
    end)

    ------------------------------------------------------------------------------
    -- 依赖检测
    ------------------------------------------------------------------------------

    TestRunner:test("依赖检测", function(env)
        local deps = {
            { name = "OpenSSL", test = function()
                local ok = pcall(require, "openssl")
                return ok
            end },
            { name = "LuaSocket", test = function()
                local ok = pcall(require, "socket")
                return ok
            end },
            { name = "LuaSQL", test = function()
                local ok = pcall(require, "luasql.sqlite3")
                return ok
            end },
            { name = "LuaJSON", test = function()
                local ok = pcall(require, "cjson")
                return ok
            end },
            { name = "LuaSec", test = function()
                local ok = pcall(require, "ssl")
                return ok
            end },
        }

        print("\n依赖检测:")
        for _, dep in ipairs(deps) do
            local supported = dep.test()
            local status = supported and "✓" or "○"
            print(string.format("  %s %s", status, dep.name))
            report:add_feature(dep.name, supported)
        end
    end)

end)

------------------------------------------------------------------------------
-- 主函数
------------------------------------------------------------------------------

local function main()
    print("========================================")
    print("  XiYuan Mailbox 跨平台兼容性测试")
    print("========================================")
    print()

    detect_platform()
    detect_lua_version()

    TestRunner:run()
    report:summary()
end

main()
