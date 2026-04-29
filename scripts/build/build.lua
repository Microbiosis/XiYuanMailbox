#!/usr/bin/env lua
--[[
    汐源邮箱 - 统一编译脚本
    自动检测操作系统并调用对应的编译脚本

    使用方式:
        lua build.lua all     -- 编译所有库
        lua build.lua socket  -- 只编译 LuaSocket
        lua build.lua ssl     -- 只编译 LuaSec
        lua build.lua lfs     -- 只编译 LuaFileSystem
]]

local _M = {
    _VERSION = "v1.0.0",
}

--------------------------------------------------------------------------------
-- 平台检测
--------------------------------------------------------------------------------
local function detect_os()
    local sep = package.config:sub(1, 1)
    if sep == "\\" then
        return "windows"
    end

    -- Unix 系统检测
    local handle = io.popen("uname -s 2>/dev/null")
    if handle then
        local result = handle:read("*a"):match("^%s*(.-)%s*$")
        handle:close()
        if result == "Darwin" then
            return "macos"
        elseif result == "Linux" then
            return "linux"
        end
    end

    return "unix"
end

local function detect_lua_version()
    local ver = rawget(_G, "_VERSION") or "Lua 5.5"
    local major, minor = ver:match("Lua (%d+)%.(%d+)")
    return tonumber(major) or 5, tonumber(minor) or 5
end

--------------------------------------------------------------------------------
-- 路径处理
--------------------------------------------------------------------------------
local function get_script_path()
    local info = debug.getinfo(1, "S")
    local path = info.source:match("@(.*)")
    if path then
        return path:gsub("[\\/][^\\/]+$", "")
    end
    return "."
end

local function join_path(...)
    local sep = package.config:sub(1, 1)
    local parts = {...}
    local result = {}
    for _, part in ipairs(parts) do
        if part and part ~= "" then
            part = part:gsub("[\\/]+", sep):gsub("[\\/]+$", "")
            result[#result + 1] = part
        end
    end
    return table.concat(result, sep)
end

--------------------------------------------------------------------------------
-- 编译函数
--------------------------------------------------------------------------------
local function exec(cmd)
    print("    执行: " .. cmd)
    local result = os.execute(cmd)
    return result == true or result == 0
end

local function build_socket_unix(libs_dir)
    print("[*] 编译 LuaSocket...")

    local src_dir = join_path(libs_dir, "luasocket_src")
    local out_dir = join_path("src", "xiyuan", "libs", "socket")

    if not io.open(src_dir .. "/luasocket.c", "r") then
        print("    [!] 源码目录不存在: " .. src_dir)
        print("    [!] 请先运行: lua build.lua download")
        return false
    end

    -- 创建输出目录
    os.execute("mkdir -p " .. out_dir)

    -- 获取 Lua include 路径
    local lua_include = "/usr/include/lua5.5"
    local handle = io.popen("lua -e \"print(package.path:match('(.-)[^/]+$'))\" 2>/dev/null")
    if handle then
        local path = handle:read("*a"):gsub("%s+", "")
        handle:close()
        if path and path ~= "" then
            lua_include = path
        end
    end

    -- 编译 core.so
    local c_files = {
        "luasocket.c", "auxiliar.c", "buffer.c", "except.c",
        "inet.c", "options.c", "tcp.c", "udp.c",
        "timeout.c", "io.c", "select.c", "mime.c"
    }

    local src_files = {}
    for _, f in ipairs(c_files) do
        src_files[#src_files + 1] = src_dir .. "/" .. f
    end

    local cmd = string.format(
        "gcc -O2 -fPIC -shared -I'%s' -o '%s/core.so' %s",
        lua_include,
        out_dir,
        table.concat(src_files, " ")
    )

    if exec(cmd) then
        -- 复制 Lua 文件
        for _, f in ipairs({"socket.lua", "url.lua", "http.lua", "ftp.lua", "smtp.lua", "ltn12.lua"}) do
            os.execute("cp " .. src_dir .. "/" .. f .. " " .. out_dir .. "/")
        end
        print("    [+] LuaSocket 编译完成")
        return true
    end

    return false
end

local function build_ssl_unix(libs_dir)
    print("[*] 编译 LuaSec...")

    local src_dir = join_path(libs_dir, "luasec_src")
    local out_file = join_path("src", "xiyuan", "libs", "ssl.so")

    if not io.open(src_dir .. "/ssl.c", "r") then
        print("    [!] 源码目录不存在: " .. src_dir)
        return false
    end

    local lua_include = "/usr/include/lua5.5"

    local cmd = string.format(
        "gcc -O2 -fPIC -shared -I'%s' -I/usr/include/openssl -o '%s' " ..
        "%s/options.c %s/x509.c %s/context.c %s/ssl.c %s/config.c %s/ec.c -lssl -lcrypto",
        lua_include, out_file,
        src_dir, src_dir, src_dir, src_dir, src_dir, src_dir
    )

    if exec(cmd) then
        print("    [+] LuaSec 编译完成")
        return true
    end

    return false
end

local function build_lfs_unix(libs_dir)
    print("[*] 编译 LuaFileSystem...")

    local src_dir = join_path(libs_dir, "lfs_src")
    local out_file = join_path("src", "xiyuan", "libs", "lfs.so")

    if not io.open(src_dir .. "/lfs.c", "r") then
        print("    [!] 源码目录不存在: " .. src_dir)
        return false
    end

    local lua_include = "/usr/include/lua5.5"

    local cmd = string.format(
        "gcc -O2 -fPIC -shared -I'%s' -o '%s' %s/lfs.c",
        lua_include, out_file, src_dir
    )

    if exec(cmd) then
        print("    [+] LuaFileSystem 编译完成")
        return true
    end

    return false
end

--------------------------------------------------------------------------------
-- 下载源码
--------------------------------------------------------------------------------
local function download_sources(libs_dir)
    print("[*] 下载第三方库源码...")

    local curl = "curl -sL"
    local tar = "tar xz"

    -- LuaSocket
    local socket_dir = join_path(libs_dir, "luasocket_src")
    if not io.open(socket_dir .. "/luasocket.c", "r") then
        print("    [*] 下载 LuaSocket...")
        os.execute(curl .. " https://lunarmodules.org/luasocket-3.1.0.tar.gz | " .. tar .. " -C " .. libs_dir)
        os.execute("mv " .. libs_dir .. "/luasocket-* " .. socket_dir)
    else
        print("    [+] LuaSocket 已存在")
    end

    -- LuaSec
    local sec_dir = join_path(libs_dir, "luasec_src")
    if not io.open(sec_dir .. "/ssl.c", "r") then
        print("    [*] 下载 LuaSec...")
        os.execute(curl .. " https://lunarmodules.org/luasec-1.3.2.tar.gz | " .. tar .. " -C " .. libs_dir)
        os.execute("mv " .. libs_dir .. "/luasec-* " .. sec_dir)
    else
        print("    [+] LuaSec 已存在")
    end

    -- LuaFileSystem
    local lfs_dir = join_path(libs_dir, "lfs_src")
    if not io.open(lfs_dir .. "/lfs.c", "r") then
        print("    [*] 下载 LuaFileSystem...")
        os.execute(curl .. " https://lunarmodules.org/luafilesystem-1.9.0.tar.gz | " .. tar .. " -C " .. libs_dir)
        os.execute("mv " .. libs_dir .. "/luafilesystem-* " .. lfs_dir)
    else
        print("    [+] LuaFileSystem 已存在")
    end

    print("    [+] 源码下载完成")
end

--------------------------------------------------------------------------------
-- 主函数
--------------------------------------------------------------------------------
local function main(args)
    local script_path = get_script_path()
    local os_type = detect_os()
    local major, minor = detect_lua_version()

    print("")
    print("========================================")
    print("  汐源邮箱 - 跨平台编译脚本")
    print("========================================")
    print("")
    print("操作系统: " .. os_type)
    print("Lua 版本: " .. major .. "." .. minor)
    print("")

    local cmd = args[1] or "help"

    if cmd == "help" or cmd == "--help" or cmd == "-h" then
        print("用法: lua build.lua <命令>")
        print("")
        print("命令:")
        print("  all       - 编译所有库")
        print("  socket    - 只编译 LuaSocket")
        print("  ssl       - 只编译 LuaSec")
        print("  lfs       - 只编译 LuaFileSystem")
        print("  download  - 只下载源码")
        print("  clean     - 清理编译产物")
        print("")
        return
    end

    local libs_dir = join_path(script_path, "..", "libs")

    if cmd == "download" then
        download_sources(libs_dir)
    elseif cmd == "clean" then
        print("[*] 清理编译产物...")
        os.execute("rm -f src/xiyuan/libs/*.so")
        os.execute("rm -rf " .. libs_dir)
        print("    [+] 清理完成")
    elseif cmd == "all" then
        download_sources(libs_dir)
        print("")
        build_lfs_unix(libs_dir)
        print("")
        build_socket_unix(libs_dir)
        print("")
        build_ssl_unix(libs_dir)
    elseif cmd == "socket" then
        download_sources(libs_dir)
        print("")
        build_socket_unix(libs_dir)
    elseif cmd == "ssl" then
        download_sources(libs_dir)
        print("")
        build_ssl_unix(libs_dir)
    elseif cmd == "lfs" then
        download_sources(libs_dir)
        print("")
        build_lfs_unix(libs_dir)
    else
        print("[!] 未知命令: " .. cmd)
        print("    运行 'lua build.lua help' 查看帮助")
    end

    print("")
    print("========================================")
    print("  完成！")
    print("========================================")
    print("")
end

-- 运行
main(arg)
