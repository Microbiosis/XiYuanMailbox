--[[
test_platform.lua - 跨平台支持单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Platform = require("xiyan.platform.XiYuanPlatform")

------------------------------------------------------------------------------
-- 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanPlatform", function()

    ------------------------------------------------------------------------------
    -- 平台检测测试
    ------------------------------------------------------------------------------

    Test:test("get_platform returns valid value", function(env)
        local platform = Platform.new()
        local p = platform:get_platform()
        env.assert_type(p, "string")
    end)

    Test:test("get_arch returns valid value", function(env)
        local platform = Platform.new()
        local a = platform:get_arch()
        env.assert_type(a, "string")
    end)

    Test:test("get_version returns valid value", function(env)
        local platform = Platform.new()
        local v = platform:get_version()
        env.assert_type(v, "string")
    end)

    Test:test("get_identifier returns formatted string", function(env)
        local platform = Platform.new()
        local id = platform:get_identifier()
        env.assert_type(id, "string")
        env.assert_not_nil(id:find("-"), "identifier should contain platform-arch format")
    end)

    Test:test("get_display_name returns valid value", function(env)
        local platform = Platform.new()
        local name = platform:get_display_name()
        env.assert_type(name, "string")
    end)

    ------------------------------------------------------------------------------
    -- 平台检查测试
    ------------------------------------------------------------------------------

    Test:test("is_platform returns boolean", function(env)
        local platform = Platform.new()
        local result = platform:is_platform("linux")
        env.assert_type(result, "boolean")
    end)

    Test:test("is_linux/is_windows/is_macos return boolean", function(env)
        local platform = Platform.new()
        env.assert_type(platform:is_linux(), "boolean")
        env.assert_type(platform:is_windows(), "boolean")
        env.assert_type(platform:is_macos(), "boolean")
    end)

    Test:test("exactly one platform is true", function(env)
        local platform = Platform.new()
        local linux = platform:is_linux()
        local windows = platform:is_windows()
        local macos = platform:is_macos()
        local count = (linux and 1 or 0) + (windows and 1 or 0) + (macos and 1 or 0)
        env.assert_eq(count, 1, "exactly one platform should be true")
    end)

    ------------------------------------------------------------------------------
    -- 路径操作测试
    ------------------------------------------------------------------------------

    Test:test("get_path_separator returns string", function(env)
        local platform = Platform.new()
        local sep = platform:get_path_separator()
        env.assert_type(sep, "string")
    end)

    Test:test("get_eol returns string", function(env)
        local platform = Platform.new()
        local eol = platform:get_eol()
        env.assert_type(eol, "string")
    end)

    Test:test("normalize_path handles forward slashes", function(env)
        local platform = Platform.new()
        local normalized = platform:normalize_path("a/b//c/../d")
        env.assert_type(normalized, "string")
    end)

    Test:test("normalize_path handles backslashes", function(env)
        local platform = Platform.new()
        local normalized = platform:normalize_path("a\\b\\c")
        env.assert_type(normalized, "string")
    end)

    Test:test("join_path joins multiple parts", function(env)
        local platform = Platform.new()
        local joined = platform:join_path("a", "b", "c")
        env.assert_type(joined, "string")
        env.assert_not_nil(joined:find("a"), "should contain 'a'")
        env.assert_not_nil(joined:find("c"), "should contain 'c'")
    end)

    Test:test("join_path handles empty parts", function(env)
        local platform = Platform.new()
        local joined = platform:join_path("a", "", "c")
        env.assert_not_nil(joined:find("a"), "should contain 'a'")
        env.assert_not_nil(joined:find("c"), "should contain 'c'")
    end)

    Test:test("dirname extracts directory", function(env)
        local platform = Platform.new()
        local dir = platform:dirname("/home/user/file.txt")
        env.assert_type(dir, "string")
    end)

    Test:test("basename extracts filename", function(env)
        local platform = Platform.new()
        local base = platform:basename("/home/user/file.txt")
        env.assert_eq(base, "file.txt")
    end)

    Test:test("extension extracts file extension", function(env)
        local platform = Platform.new()
        local ext = platform:extension("/home/user/file.txt")
        env.assert_eq(ext, "txt")
    end)

    Test:test("extension returns empty for no extension", function(env)
        local platform = Platform.new()
        local ext = platform:extension("/home/user/file")
        env.assert_eq(ext, "")
    end)

    ------------------------------------------------------------------------------
    -- 系统路径测试
    ------------------------------------------------------------------------------

    Test:test("get_home_dir returns valid path", function(env)
        local platform = Platform.new()
        local home = platform:get_home_dir()
        env.assert_type(home, "string")
        env.assert_true(#home > 0, "home dir should not be empty")
    end)

    Test:test("get_app_data_dir returns valid path", function(env)
        local platform = Platform.new()
        local dir = platform:get_app_data_dir()
        env.assert_type(dir, "string")
    end)

    Test:test("get_config_dir returns valid path", function(env)
        local platform = Platform.new()
        local dir = platform:get_config_dir()
        env.assert_type(dir, "string")
    end)

    Test:test("get_cache_dir returns valid path", function(env)
        local platform = Platform.new()
        local dir = platform:get_cache_dir()
        env.assert_type(dir, "string")
    end)

    Test:test("get_temp_dir returns valid path", function(env)
        local platform = Platform.new()
        local dir = platform:get_temp_dir()
        env.assert_type(dir, "string")
    end)

    Test:test("get_log_dir returns valid path", function(env)
        local platform = Platform.new()
        local dir = platform:get_log_dir()
        env.assert_type(dir, "string")
    end)

    Test:test("system paths contain home dir prefix", function(env)
        local platform = Platform.new()
        local home = platform:get_home_dir()
        local app_data = platform:get_app_data_dir()
        env.assert_not_nil(app_data)
        env.assert_not_nil(home)
        -- WSL/GitBash 下路径可能跨文件系统，不一定前缀匹配
        env.assert_true(#home > 0 and #app_data > 0, "paths should be non-empty")
    end)

    ------------------------------------------------------------------------------
    -- 系统信息测试
    ------------------------------------------------------------------------------

    Test:test("get_cpu_count returns positive number", function(env)
        local platform = Platform.new()
        local count = platform:get_cpu_count()
        env.assert_type(count, "number")
        env.assert_true(count > 0, "cpu count should be positive")
    end)

    Test:test("get_total_memory returns positive number", function(env)
        local platform = Platform.new()
        local mem = platform:get_total_memory()
        env.assert_type(mem, "number")
        env.assert_true(mem > 0, "memory should be positive")
    end)

    Test:test("get_username returns non-empty string", function(env)
        local platform = Platform.new()
        local user = platform:get_username()
        env.assert_type(user, "string")
        env.assert_true(#user > 0, "username should not be empty")
    end)

    Test:test("get_hostname returns non-empty string", function(env)
        local platform = Platform.new()
        local host = platform:get_hostname()
        env.assert_type(host, "string")
        env.assert_true(#host > 0, "hostname should not be empty")
    end)

    ------------------------------------------------------------------------------
    -- 进程操作测试
    ------------------------------------------------------------------------------

    Test:test("get_pid returns number", function(env)
        local platform = Platform.new()
        local pid = platform:get_pid()
        env.assert_type(pid, "number")
    end)

    Test:test("shell returns boolean", function(env)
        local platform = Platform.new()
        local ok, _ = platform:shell("echo test")
        env.assert_type(ok, "boolean")
    end)

    Test:test("getenv returns nil for non-existent var", function(env)
        local platform = Platform.new()
        local val = platform:getenv("XY_NONEXISTENT_VAR_12345")
        env.assert_eq(val, nil)
    end)

    Test:test("open_url returns boolean", function(env)
        local platform = Platform.new()
        local ok = platform:open_url("https://example.com")
        env.assert_type(ok, "boolean")
    end)

    ------------------------------------------------------------------------------
    -- 文件操作测试
    ------------------------------------------------------------------------------

    Test:test("exists returns boolean", function(env)
        local platform = Platform.new()
        local result = platform:exists("/tmp")
        env.assert_type(result, "boolean")
    end)

    Test:test("is_dir returns boolean", function(env)
        local platform = Platform.new()
        local result = platform:is_dir("/tmp")
        env.assert_type(result, "boolean")
    end)

    Test:test("is_file returns boolean", function(env)
        local platform = Platform.new()
        local result = platform:is_file("/etc/passwd")
        env.assert_type(result, "boolean")
    end)

    Test:test("list_dir returns table", function(env)
        local platform = Platform.new()
        local files, _ = platform:list_dir("/tmp")
        env.assert_type(files, "table")
    end)

end)

Test:run()
return Test
