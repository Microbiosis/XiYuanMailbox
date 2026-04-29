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

-- 需要系统安装的依赖
local SYSTEM_DEPS = {
    {name = "openssl", display = "lua-openssl"},
}

-- 已集成源码的依赖（不需要编译）
local INTEGRATED_DEPS = {
    {name = "lfs", display = "LuaFileSystem", source = "luafilesystem v1.9.0"},
    {name = "lanes", display = "LuaLanes", source = "lanes v3.16.0"},
    {name = "socket", display = "LuaSocket", source = "luasocket v3.1.0"},
    {name = "ssl", display = "LuaSec", source = "luasec v1.3.2"},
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

    -- LuaRocks（可选，用于安装额外依赖）
    print("")
    print("[*] LuaRocks:")
    if env.has_luarocks then
        print("    ✓ 已安装")
    else
        print("    (可选) 未安装，不影响核心功能")
    end

    -- 已集成的源码模块（无需编译）
    print("")
    print("[*] 已集成源码（无需编译）:")
    for _, dep in ipairs(INTEGRATED_DEPS) do
        -- 先检查项目内集成的模块
        local sep = package.config:sub(1,1)
        local libs_path = project_root .. sep .. "src" .. sep .. "xiyuan" .. sep .. "libs"

        -- 检查各种可能的文件位置
        local found = false
        local locations = {
            libs_path .. sep .. "_vendors" .. sep .. dep.name .. ".lua",    -- _vendors/lanes.lua, _vendors/socket.lua
            libs_path .. sep .. "_vendors" .. sep .. dep.name .. sep .. dep.name .. ".lua", -- _vendors/socket/socket.lua
            libs_path .. sep .. "_vendors" .. sep .. dep.name .. sep .. "init.lua", -- _vendors/mime/init.lua
            libs_path .. sep .. dep.name .. ".lua",      -- xxx.lua
            libs_path .. sep .. dep.name .. ".so",       -- xxx.so
            libs_path .. sep .. dep.name .. sep .. "core.so", -- socket/core.so
            libs_path .. sep .. dep.name .. sep .. dep.name .. ".lua", -- socket/socket.lua
            libs_path .. sep .. dep.name .. sep .. "init.lua", -- socket/init.lua, mime/init.lua
        }

        for _, loc in ipairs(locations) do
            if file_exists(loc) then
                print("    ✓ " .. dep.display .. " (源码集成: " .. dep.source .. ")")
                found = true
                break
            end
        end

        if not found then
            -- 回退到标准 require
            local ok = check_module(dep.name)
            if ok then
                print("    ✓ " .. dep.display .. " (系统安装)")
            else
                print("    ✗ " .. dep.display .. " (未找到)")
                table.insert(issues, dep.display .. " 未集成")
            end
        end
    end

    -- 需要系统安装的依赖
    print("")
    print("[*] 可选依赖（增强功能）:")
    local optional_count = 0
    for _, dep in ipairs(SYSTEM_DEPS) do
        if check_module(dep.name) then
            print("    ✓ " .. dep.display)
        else
            print("    (可选) " .. dep.display .. " (缺失)")
            optional_count = optional_count + 1
        end
    end
    
    if optional_count > 0 then
        print("    ")
        print("    注: 以上为可选依赖，缺失不影响核心功能")
        print("        如需加密邮件或 TSL 连接，请安装:")
        print("        luarocks install luasocket")
        print("        luarocks install luasec")
        print("        luarocks install lua-openssl")
    end

    -- 配置
    print("")
    print("[*] 配置:")
    local secrets = join_path(project_root, "config", CONFIG_FILE)
    if file_exists(secrets) then
        print("    ✓ secrets.key 已配置")
    else
        print("    (可选) secrets.key 未配置")
        print("    运行 xiyuan config 进行配置")
    end

    -- 汇总
    print("")
    print("========================================")
    if #issues == 0 then
        print("✓ 环境检查通过，核心功能可用")
        print("")
        print("快速开始:")
        print("  xiyuan account   # 添加账户")
        print("  xiyuan list     # 查看邮件")
        print("  xiyuan status   # 系统状态")
    else
        print("[!] 发现 " .. #issues .. " 个问题:")
        for _, issue in ipairs(issues) do
            print("    - " .. issue)
        end
        print("")
        print("建议运行:")
        print("  xiyuan config   # 配置向导")
    end

    return #issues
end

return _M
