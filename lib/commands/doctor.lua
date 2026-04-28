--========================================
-- doctor 命令
-- 环境诊断工具
--========================================

local _M = {}

-- 引入公共工具模块
local io_utils = require("utils.io")
local platform = require("utils.platform")

local join_path = io_utils.join_path
local file_exists = io_utils.file_exists
local check_module = io_utils.check_module

--========================================
-- 模块常量
--========================================

local REQUIRED_DEPS = {
    {name = "socket", display = "LuaSocket"},
    {name = "ssl", display = "LuaSec"},
    {name = "lfs", display = "LuaFileSystem"},
    {name = "openssl", display = "lua-openssl"},
}

local CONFIG_FILE = "secrets.key"
local MIN_LUA_VERSION = 505  -- Lua 5.5 = 505 (major*100 + minor)

--========================================
-- 私有函数
--========================================

--- 获取环境信息
--- @return table 环境信息
local function get_env_info()
    local env = {}

    -- 操作系统
    env.os = platform.get_os()

    -- Lua 版本
    env.lua_version = _VERSION:match("%d+%.%d+") or "0.0"

    -- LuaJIT
    local ok, jit = pcall(require, "jit")
    if ok and jit then
        env.lua_impl = "LuaJIT"
        env.is_luajit = true
    else
        env.lua_impl = "Lua " .. env.lua_version
        env.is_luajit = false
    end

    -- LuaRocks
    env.has_luarocks = platform.command_exists("luarocks")

    return env
end

--- 检查 Lua 版本是否满足要求
--- @param version string 版本号
--- @return boolean 是否满足
local function check_lua_version(version)
    local major, minor = version:match("(%d+)%.(%d+)")
    if not major or not minor then return false end
    local num = tonumber(major) * 100 + tonumber(minor)
    return num >= MIN_LUA_VERSION
end

--========================================
-- 公共函数
--========================================

--- 运行环境诊断
--- @param project_root string 项目根目录
--- @return number 问题数量
function _M.run(project_root)
    print("========================================")
    print("  汐源邮箱环境诊断")
    print("========================================")
    print("")

    local issues = {}
    local env = get_env_info()

    -- 操作系统
    print("[*] 操作系统:")
    print("    " .. env.os:upper())

    -- Lua 版本
    print("")
    print("[*] Lua 环境:")
    print("    版本: " .. env.lua_impl)
    if env.is_luajit then
        print("    [!] LuaJIT 兼容 Lua 5.1，本项目需要 Lua 5.5+")
        table.insert(issues, "Lua 版本不兼容")
    elseif not check_lua_version(env.lua_version) then
        print("    [!] 版本过低，需要 5.5+")
        table.insert(issues, "Lua 版本过低")
    else
        print("    ✓ 版本符合要求")
    end

    -- LuaRocks
    print("")
    print("[*] LuaRocks:")
    if env.has_luarocks then
        print("    ✓ 已安装")
    else
        print("    [!] 未安装")
        table.insert(issues, "LuaRocks 未安装")
    end

    -- 依赖
    print("")
    print("[*] 依赖:")
    for _, dep in ipairs(REQUIRED_DEPS) do
        if check_module(dep.name) then
            print("    ✓ " .. dep.display)
        else
            print("    ✗ " .. dep.display .. " (缺失)")
            table.insert(issues, dep.display .. " 缺失")
        end
    end

    -- 配置
    print("")
    print("[*] 配置:")
    local secrets = join_path(project_root, "config", CONFIG_FILE)
    if file_exists(secrets) then
        print("    ✓ secrets.key 已配置")
    else
        print("    [!] secrets.key 未配置")
        table.insert(issues, "配置文件缺失")
    end

    -- 汇总
    print("")
    print("========================================")
    if #issues == 0 then
        print("✓ 环境检查通过")
    else
        print("[!] 发现 " .. #issues .. " 个问题:")
        for _, issue in ipairs(issues) do
            print("    - " .. issue)
        end
        print("")
        print("建议运行:")
        print("  xiyuan install    # 安装依赖")
        print("  xiyuan config     # 配置向导")
    end

    return #issues
end

return _M
