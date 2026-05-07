#!/usr/bin/env lua
--- XiYuan Mailbox - Main Entry Point (Lua 脚本入口，Rust 宿主机也可直接调用)
-- V3.4.0 "Coral" (珊瑚)
-- Runtime: Rust (宿主机) + Lua 5.5 (逻辑层)

local APP_NAME = "XiYuan Mailbox"
local APP_VERSION = "3.4.0"
local APP_CODE_NAME = "Coral"
local APP_DESCRIPTION = "Rust host + Lua 5.5 logic layer"

------------------------------------------------------------------------------
-- Local Path Setup
------------------------------------------------------------------------------

-- Get script directory (works on Unix and Windows)
local function get_script_path()
    local path = arg[0] or "./"
    -- Windows: convert backslash to forward slash
    path = path:gsub("\\", "/")
    -- Remove trailing filename
    path = path:match("^(.*/)") or "./"
    -- Handle relative paths
    if path:sub(1, 1) ~= "/" and path:sub(1, 2) ~= "./" then
        path = "./" .. path
    end
    return path
end

local SCRIPT_PATH = get_script_path()

-- Add source paths to package.path
-- require("xiyan.init") -> xiyan/init -> src/xiyan/init.lua (with src/?.lua)
-- require("xiyan.core.XiYuanConfig") -> xiyan/core/XiYuanConfig -> src/xiyan/core/XiYuanConfig.lua
local paths_to_add = {
    SCRIPT_PATH .. "?.lua",
    SCRIPT_PATH .. "?/init.lua",
    SCRIPT_PATH .. "xiyan/?.lua",
    SCRIPT_PATH .. "xiyan/?/init.lua",
}
for _, p in ipairs(paths_to_add) do
    if package.path:find(p, 1, true) == nil then
        package.path = p .. ";" .. package.path
    end
end

------------------------------------------------------------------------------
-- Main Entry Point
------------------------------------------------------------------------------

local function main(args)
    -- Parse command line arguments
    local mode = "tui"
    local debug_mode = false
    local verbose_mode = false
    local show_help = false
    local config_file = nil
    
    for i, v in ipairs(args) do
        if v == "--help" or v == "-h" then
            show_help = true
        elseif v == "--gui" then
            mode = "gui"
        elseif v == "--tui" then
            mode = "tui"
        elseif v == "--cli" then
            mode = "cli"
        elseif v == "--debug" then
            debug_mode = true
        elseif v == "--verbose" then
            verbose_mode = true
        elseif v == "--version" or v == "-v" then
            print(APP_NAME .. " V" .. APP_VERSION .. " \"" .. APP_CODE_NAME .. "\"")
            print(APP_DESCRIPTION)
            return 0
        elseif v:match("^%-%-config=") then
            config_file = v:match("^%-%-config=(.+)")
        end
    end
    
    -- Show help
    if show_help then
        print(APP_NAME .. " V" .. APP_VERSION .. " \"" .. APP_CODE_NAME .. "\"")
        print("Usage: " .. arg[0] .. " [OPTIONS]")
        print()
        print("Options:")
        print("  --gui           Start in GUI mode")
        print("  --tui           Start in TUI mode (default)")
        print("  --cli           Start in CLI mode")
        print("  --debug         Enable debug mode")
        print("  --verbose       Enable verbose output")
        print("  --config=<file> Specify config file")
        print("  --help, -h      Show this help")
        print("  --version, -v   Show version")
        return 0
    end
    
    -- Print startup banner
    print([[
         ~  ~  ~  ~  ~  ~  ~  ~  ~  ~
      ~       汐 源 邮 箱        ~
      ~   ]] .. APP_NAME .. [[   ~
      ~  V]] .. APP_VERSION .. [["]] .. APP_CODE_NAME .. [[" 珊瑚  ~
      ~  潮汐之源 · 连接无限    ~
      ~  Rust · Lua 5.5 · Coral ~
         ~  ~  ~  ~  ~  ~  ~  ~  ~  ~]])
    print()
    
    -- 跨平台环境检查
    local XiYuanEnv = require("xiyan.platform.XiYuanEnv")
    local env = XiYuanEnv.new()
    local env_result = env:check()
    if verbose_mode then
        print("[VERBOSE] Env: " .. env:get_env_summary())
        if #env_result.issues > 0 then print() end
    end
    if not env_result.ok then
        for _, issue in ipairs(env_result.issues) do
            if issue.level == "error" then
                print("[FATAL] " .. issue.message)
                print("  修复: " .. (issue.fix or "N/A"))
                return 1
            end
        end
    end

    -- 初始化 Lua 5.5 增量 GC 策略
    local XiYuanGC = require("xiyan.core.XiYuanGC")
    local gc = XiYuanGC.new({})
    gc:init()

    -- Debug info
    if verbose_mode then
        print("[VERBOSE] Lua version: " .. _VERSION)
        print("[VERBOSE] Script path: " .. SCRIPT_PATH)
        print("[VERBOSE] Mode: " .. mode)
        print("[VERBOSE] GC mode: " .. (gc:stats().mode or "unknown"))
        print("[VERBOSE] Memory: " .. string.format("%.1f MB", gc:memory_mb()))
        print()
    end

    -- Load and initialize the application
    local XiYuanApp = require("xiyan.init")
    local app = XiYuanApp.new({ gc = gc })

    -- Run
    local ok, err = pcall(function()
        local init_ok, init_err = app:init({
            mode = mode,
            debug = debug_mode,
            verbose = verbose_mode,
            config_file = config_file,
        })
        if not init_ok then
            error("初始化失败: " .. tostring(init_err), 2)
        end
        app:run()
    end)

    if not ok then
        print()
        print("[ERROR] Failed to start: " .. tostring(err))
        if debug_mode then
            print(debug.traceback())
        end
        return 1
    end
    
    return 0
end

------------------------------------------------------------------------------
-- Entry Point
------------------------------------------------------------------------------

-- Run main function with command line arguments
local args = {...}
os.exit(main(args))
