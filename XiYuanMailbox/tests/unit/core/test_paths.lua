--[[
test_paths.lua - XiYuanPaths 单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Paths = require("xiyan.core.XiYuanPaths")

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanPaths", function()

    ------------------------------------------------------------------------------
    -- 平台检测测试
    ------------------------------------------------------------------------------

    Test:test("get_os", function(env)
        local os = Paths.get_os()
        env.assert_true(os == "windows" or os == "macos" or os == "linux" or os == "unix")
    end)

    Test:test("is_windows", function(env)
        local result = Paths.is_windows()
        env.assert_type(result, "boolean")
    end)

    Test:test("is_macos", function(env)
        local result = Paths.is_macos()
        env.assert_type(result, "boolean")
    end)

    Test:test("is_linux", function(env)
        local result = Paths.is_linux()
        env.assert_type(result, "boolean")
    end)

    ------------------------------------------------------------------------------
    -- 路径分隔符测试
    ------------------------------------------------------------------------------

    Test:test("normalize_sep", function(env)
        local sep = Paths.normalize_sep()
        env.assert_true(sep == "/" or sep == "\\")
    end)

    Test:test("to_forward_slash", function(env)
        local result = Paths.to_forward_slash("a\\b\\c")
        env.assert_true(result:find("/") ~= nil)
    end)

    Test:test("to_back_slash", function(env)
        local result = Paths.to_back_slash("a/b/c")
        env.assert_true(result:find("\\") ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- 基础路径操作测试
    ------------------------------------------------------------------------------

    Test:test("normalize", function(env)
        env.assert_eq(Paths.normalize("a/b/c"), "a/b/c")
        env.assert_eq(Paths.normalize("./a"), "a")
        env.assert_eq(Paths.normalize("a/../b"), "b")
    end)

    Test:test("dirname", function(env)
        env.assert_eq(Paths.dirname("/home/user/file.lua"), "/home/user")
        env.assert_eq(Paths.dirname("file.lua"), ".")
        env.assert_eq(Paths.dirname("/file.lua"), "/")
    end)

    Test:test("basename", function(env)
        env.assert_eq(Paths.basename("/home/user/file.lua"), "file.lua")
        env.assert_eq(Paths.basename("file.lua"), "file.lua")
        env.assert_eq(Paths.basename("/home/user/"), "")
    end)

    Test:test("extname", function(env)
        env.assert_eq(Paths.extname("file.lua"), ".lua")
        env.assert_eq(Paths.extname("file.tar.gz"), ".gz")
        env.assert_eq(Paths.extname("file"), "")
        env.assert_eq(Paths.extname(".hidden"), "")
    end)

    Test:test("join", function(env)
        env.assert_eq(Paths.join("a", "b", "c"), "a/b/c")
        env.assert_eq(Paths.join("a/", "b"), "a/b")
        env.assert_eq(Paths.join("/a", "b"), "/a/b")
    end)

    Test:test("is_absolute", function(env)
        env.assert_true(Paths.is_absolute("/home/user"))
        env.assert_true(Paths.is_absolute("C:\\Users"))
        env.assert_false(Paths.is_absolute("relative/path"))
        env.assert_false(Paths.is_absolute("./file"))
    end)

    Test:test("is_relative", function(env)
        env.assert_false(Paths.is_relative("/absolute"))
        env.assert_true(Paths.is_relative("relative"))
        env.assert_true(Paths.is_relative("./path"))
    end)

    Test:test("absolute", function(env)
        local abs = Paths.absolute(".")
        env.assert_true(Paths.is_absolute(abs))
    end)

    ------------------------------------------------------------------------------
    -- 路径展开测试
    ------------------------------------------------------------------------------

    Test:test("expand_user", function(env)
        local result = Paths.expand_user("~/.bashrc")
        env.assert_true(result:find("~") == nil)
    end)

    Test:test("expand_env", function(env)
        -- 设置临时环境变量
        os.setenv("TEST_VAR", "test_value")
        local result = Paths.expand_env("$TEST_VAR/path")
        env.assert_true(result:find("test_value") ~= nil)
    end)

    Test:test("expand", function(env)
        local result = Paths.expand("~/test")
        env.assert_true(Paths.is_absolute(result))
    end)

    ------------------------------------------------------------------------------
    -- 目录操作测试
    ------------------------------------------------------------------------------

    Test:test("split", function(env)
        local parts = Paths.split("a/b/c")
        env.assert_eq(#parts, 3)
        env.assert_eq(parts[1], "a")
        env.assert_eq(parts[2], "b")
        env.assert_eq(parts[3], "c")
    end)

    Test:test("depth", function(env)
        env.assert_eq(Paths.depth("a/b/c"), 3)
        env.assert_eq(Paths.depth("a"), 1)
        env.assert_eq(Paths.depth("/"), 1)
    end)

    Test:test("parent", function(env)
        env.assert_eq(Paths.parent("/home/user/file"), "/home/user")
        env.assert_eq(Paths.parent("a/b"), "a")
    end)

    Test:test("child", function(env)
        env.assert_eq(Paths.child("/home/user", "file"), "/home/user/file")
    end)

    ------------------------------------------------------------------------------
    -- 文件系统查询测试
    ------------------------------------------------------------------------------

    Test:test("exists", function(env)
        env.assert_true(Paths.exists("."))
        env.assert_false(Paths.exists("./nonexistent_file_xyz"))
    end)

    Test:test("is_file", function(env)
        env.assert_false(Paths.is_file("."))
        env.assert_true(Paths.is_file("./README.md"))
    end)

    Test:test("is_dir", function(env)
        env.assert_true(Paths.is_dir("."))
        env.assert_false(Paths.is_dir("./README.md"))
    end)

    ------------------------------------------------------------------------------
    -- 用户目录测试
    ------------------------------------------------------------------------------

    Test:test("home", function(env)
        local home = Paths.home()
        env.assert_true(home ~= nil)
        env.assert_true(Paths.is_absolute(home))
    end)

    Test:test("config_dir", function(env)
        local config = Paths.config_dir()
        env.assert_true(config ~= nil)
    end)

    Test:test("data_dir", function(env)
        local data = Paths.data_dir()
        env.assert_true(data ~= nil)
    end)

    Test:test("cache_dir", function(env)
        local cache = Paths.cache_dir()
        env.assert_true(cache ~= nil)
    end)

    Test:test("app_dir", function(env)
        local app = Paths.app_dir("xiyuan-mailbox")
        env.assert_true(app ~= nil)
    end)

    ------------------------------------------------------------------------------
    -- 临时文件测试
    ------------------------------------------------------------------------------

    Test:test("temp_dir", function(env)
        local temp = Paths.temp_dir()
        env.assert_true(temp ~= nil)
    end)

    Test:test("temp_file", function(env)
        local tmp = Paths.temp_file()
        env.assert_true(tmp ~= nil)
        env.assert_true(tmp:find("tmp") ~= nil or tmp:find("temp") ~= nil)
    end)

    Test:test("make_temp_dir", function(env)
        local dir = Paths.make_temp_dir()
        env.assert_true(dir ~= nil)
        env.assert_true(Paths.is_dir(dir))
        -- 清理
        Paths.rmdir(dir)
    end)

    ------------------------------------------------------------------------------
    -- 工作目录测试
    ------------------------------------------------------------------------------

    Test:test("cwd", function(env)
        local cwd = Paths.cwd()
        env.assert_true(cwd ~= nil)
        env.assert_true(Paths.is_absolute(cwd))
    end)

    ------------------------------------------------------------------------------
    -- 路径比较测试
    ------------------------------------------------------------------------------

    Test:test("same", function(env)
        env.assert_true(Paths.same("a/b", "a/b"))
        env.assert_true(Paths.same("./a/b", "a/b"))
        env.assert_false(Paths.same("a/b", "a/c"))
    end)

    Test:test("inside", function(env)
        env.assert_true(Paths.inside("a/b/c", "a/b"))
        env.assert_true(Paths.inside("a/b", "a"))
        env.assert_false(Paths.inside("a", "a/b"))
    end)

    Test:test("diff", function(env)
        local result = Paths.diff("/a/b/c", "/a/b")
        env.assert_eq(result, "c")
    end)

end)
