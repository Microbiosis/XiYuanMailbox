#!/usr/bin/env lua
--[[
install.lua - XiYuan Mailbox 安装脚本

汐源邮箱 - 潮汐之源，连接无限

此脚本用于安装 XiYuan Mailbox 到系统。
]]

local lfs_available, lfs = pcall(require, "lfs")

local INSTALL_PREFIX = os.getenv("PREFIX") or "/usr/local"
local DATA_PREFIX = os.getenv("DATA_PREFIX") or "/var/lib/xiyuan"
local CONFIG_PREFIX = os.getenv("CONFIG_PREFIX") or "/etc/xiyuan"
local BIN_PREFIX = os.getenv("BIN_PREFIX") or INSTALL_PREFIX .. "/bin"
local LUA_PREFIX = os.getenv("LUA_PREFIX") or INSTALL_PREFIX .. "/share/xiyuan"

local SOURCE_DIR = arg and arg[0] and arg[0]:match("^(.*/)") or "./"
SOURCE_DIR = SOURCE_DIR:gsub("/scripts$", ""):gsub("/bin$", "")

local function log(msg)
    print("[安装] " .. msg)
end

local function error_exit(msg)
    io.stderr:write("[错误] " .. msg .. "\n")
    os.exit(1)
end

local function copy_file(src, dst)
    local src_file = io.open(src, "rb")
    if not src_file then
        return false, "无法打开源文件: " .. src
    end

    local dst_file = io.open(dst, "wb")
    if not dst_file then
        src_file:close()
        return false, "无法创建目标文件: " .. dst
    end

    local content = src_file:read("*all")
    src_file:close()
    dst_file:write(content)
    dst_file:close()

    return true
end

local function copy_dir(src, dst)
    if not lfs_available then
        error_exit("需要 LuaFileSystem 库")
    end

    local function copy_dir_recursive(src, dst)
        lfs.mkdir(dst)

        for entry in lfs.dir(src) do
            if entry ~= "." and entry ~= ".." then
                local src_path = src .. "/" .. entry
                local dst_path = dst .. "/" .. entry
                local attr = lfs.attributes(src_path)

                if attr.mode == "directory" then
                    copy_dir_recursive(src_path, dst_path)
                elseif attr.mode == "file" then
                    local ok, err = copy_file(src_path, dst_path)
                    if not ok then
                        log("警告: " .. err)
                    end
                end
            end
        end
    end

    copy_dir_recursive(src, dst)
end

local function install_files()
    log("开始安装 XiYuan Mailbox V3.3.0")

    log("安装路径: " .. INSTALL_PREFIX)
    log("数据目录: " .. DATA_PREFIX)
    log("配置目录: " .. CONFIG_PREFIX)

    -- 创建目录
    log("创建目录结构...")

    local dirs = {
        BIN_PREFIX,
        LUA_PREFIX,
        CONFIG_PREFIX,
        DATA_PREFIX,
    }

    for _, dir in ipairs(dirs) do
        if not lfs_available or not lfs.mkdir(dir) then
            os.execute("mkdir -p " .. dir)
        end
    end

    -- 复制 Lua 模块
    log("复制 Lua 模块...")
    local lua_src = SOURCE_DIR .. "/src"
    local lua_dst = LUA_PREFIX
    copy_dir(lua_src, lua_dst)

    -- 复制配置文件
    log("复制配置文件...")
    local config_src = SOURCE_DIR .. "/config"
    local config_dst = CONFIG_PREFIX .. "/xiyuan"
    copy_dir(config_src, config_dst)

    -- 复制文档
    log("复制文档...")
    local docs_src = SOURCE_DIR .. "/docs"
    local docs_dst = LUA_PREFIX .. "/docs"
    copy_dir(docs_src, docs_dst)

    -- 创建启动脚本
    log("创建启动脚本...")
    local launcher_content = string.format([[#!/bin/sh
# XiYuan Mailbox 启动脚本
# 汐源邮箱 - 潮汐之源，连接无限

LUA_PATH="%s/?.lua;%s/?/init.lua;;" LUA_CPATH="%s/?.so;%s/?.dll;;" exec lua -e "package.path = package.path .. ';%s/?.lua;%s/?/init.lua'" "%s/src/xiyan/init.lua" "$@"
]], LUA_PREFIX, LUA_PREFIX, INSTALL_PREFIX, INSTALL_PREFIX, LUA_PREFIX, LUA_PREFIX, LUA_PREFIX)

    local launcher_path = BIN_PREFIX .. "/xiyuan"
    local launcher_file = io.open(launcher_path, "w")
    if launcher_file then
        launcher_file:write(launcher_content)
        launcher_file:close()
        os.execute("chmod +x " .. launcher_path)
    else
        log("警告: 无法创建启动脚本")
    end

    log("安装完成!")
    log("")
    log("运行以下命令启动:")
    log("  " .. launcher_path)
    log("")
    log("配置文件位于: " .. CONFIG_PREFIX .. "/xiyuan")
    log("数据存储于: " .. DATA_PREFIX)
end

local function uninstall_files()
    log("开始卸载 XiYuan Mailbox")

    log("移除 Lua 模块: " .. LUA_PREFIX)
    os.execute("rm -rf " .. LUA_PREFIX)

    log("移除配置文件: " .. CONFIG_PREFIX .. "/xiyuan")
    os.execute("rm -rf " .. CONFIG_PREFIX .. "/xiyuan")

    log("移除启动脚本: " .. BIN_PREFIX .. "/xiyuan")
    os.execute("rm -f " .. BIN_PREFIX .. "/xiyuan")

    log("卸载完成!")
end

local function main()
    local cmd = arg and arg[1] or "install"

    if cmd == "uninstall" or cmd == "remove" then
        uninstall_files()
    else
        install_files()
    end
end

main()
