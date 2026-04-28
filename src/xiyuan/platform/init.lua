--[[
    平台兼容层统一入口 / Platform Abstraction Layer Entry Point

    三合一方案：LuaFileSystem + 协程 + 优雅降级
    Three-in-one: LuaFileSystem + Coroutines + Graceful Degradation

    特性：
    - 统一的跨平台 API
    - 自动检测可用功能
    - 优雅降级（无 LuaLanes 时使用协程）
    - Lua 5.5 标准兼容

    @module xiyuan.platform
    @version 1.0
]]

local _M = {}

_M._VERSION = "1.0"

--------------------------------------------------------------------------------
-- 模块引用
--------------------------------------------------------------------------------

local runtime = require("xiyuan.platform.runtime")
local fs = require("xiyuan.platform.fs")
local path = require("xiyuan.platform.path")
local shell = require("xiyuan.platform.shell")
local async = require("xiyuan.platform.async")

--------------------------------------------------------------------------------
-- 导出子模块
--------------------------------------------------------------------------------

_M.runtime = runtime
_M.fs = fs
_M.path = path
_M.shell = shell
_M.async = async

--------------------------------------------------------------------------------
-- 初始化状态
--------------------------------------------------------------------------------

local initialized = false

--------------------------------------------------------------------------------
-- 初始化函数
--------------------------------------------------------------------------------

--[[
    初始化平台兼容层
    自动检测可用功能并设置最佳配置

    @param options table 配置选项
        - lfs_priority: boolean 是否优先使用 LuaFileSystem
        - async_backend: string "lanes" | "coroutine" | "auto"
        - verbose: boolean 是否输出详细信息
    @return boolean 是否成功
]]
function _M.init(options)
    options = options or {}
    options.async_backend = options.async_backend or "auto"
    options.verbose = options.verbose or false

    if initialized then
        if options.verbose then
            print("[platform] Already initialized")
        end
        return true
    end

    -- 检测运行时环境
    runtime.detect()

    if options.verbose then
        print("[platform] Initializing...")
        print("  OS: " .. runtime.os())
        print("  Lua: " .. runtime.lua_version)
        print("  LuaFileSystem: " .. (runtime.has_lfs() and "yes" or "no"))
        print("  LuaLanes: " .. (runtime.has_lanes() and "yes" or "no"))
    end

    -- 初始化文件系统
    fs.init()

    -- 选择异步后端
    local async_backend = options.async_backend
    if async_backend == "auto" then
        if runtime.has_lanes() then
            async_backend = "lanes"
        else
            async_backend = "coroutine"
        end
    end

    -- 初始化异步模块
    local ok, err = async.init({
        backend = async_backend,
        verbose = options.verbose
    })

    if not ok then
        if options.verbose then
            print("[platform] Async init failed: " .. tostring(err))
            print("[platform] Falling back to coroutine backend")
        end
        async.init({ backend = "coroutine", verbose = options.verbose })
    elseif options.verbose then
        print("  Async backend: " .. async.backend())
    end

    initialized = true

    if options.verbose then
        print("[platform] Initialization complete")
    end

    return true
end

--------------------------------------------------------------------------------
-- 快捷方法
--------------------------------------------------------------------------------

--[[
    获取当前工作目录
    @return string 目录路径
]]
function _M.cwd()
    return fs.currentdir()
end

--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.tmpdir()
    return fs.tempdir()
end

--[[
    连接路径
    @param ... string 路径组件
    @return string 完整路径
]]
function _M.join(...)
    return path.join(...)
end

--[[
    获取文件名
    @param filepath string 文件路径
    @return string 文件名
]]
function _M.basename(filepath)
    return path.basename(filepath)
end

--[[
    获取目录名
    @param filepath string 文件路径
    @return string 目录名
]]
function _M.dirname(filepath)
    return path.dirname(filepath)
end

--[[
    获取文件扩展名
    @param filepath string 文件路径
    @return string 扩展名（不含点）
]]
function _M.extname(filepath)
    return path.extname(filepath)
end

--[[
    检查路径是否为绝对路径
    @param filepath string 文件路径
    @return boolean 是否绝对路径
]]
function _M.is_absolute(filepath)
    return path.is_absolute(filepath)
end

--[[
    读取文件
    @param filepath string 文件路径
    @return string|nil 内容，nil 表示错误
    @return string|nil 错误信息
]]
function _M.read(filepath)
    return fs.read(filepath)
end

--[[
    写入文件
    @param filepath string 文件路径
    @param content string 内容
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.write(filepath, content)
    return fs.write(filepath, content)
end

--[[
    执行 Shell 命令
    @param cmd string 命令
    @return number 退出码
    @return string 输出
]]
function _M.exec(cmd)
    return shell.exec(cmd)
end

--[[
    异步执行函数
    @param fn function 要执行的函数
    @param ... any 参数
    @return async.task 任务对象
]]
function _M.async(fn, ...)
    return async.task(fn, ...)
end

--[[
    睡眠（秒）
    @param seconds number 秒数
]]
function _M.sleep(seconds)
    async.sleep(seconds)
end

--------------------------------------------------------------------------------
-- 状态查询
--------------------------------------------------------------------------------

--[[
    检查是否已初始化
    @return boolean 是否已初始化
]]
function _M.is_initialized()
    return initialized
end

--[[
    获取平台信息
    @return table 平台信息
]]
function _M.info()
    return {
        os = runtime.os(),
        arch = runtime.arch(),
        lua_version = runtime.lua_version(),
        lua_jit = runtime.has_jit(),
        lfs = runtime.has_lfs(),
        lanes = runtime.has_lanes(),
        async_backend = async.backend(),
        initialized = initialized
    }
end

--------------------------------------------------------------------------------
-- 平台检测快捷方法
--------------------------------------------------------------------------------

--[[
    是否为 Windows
    @return boolean
]]
function _M.is_windows()
    return runtime.is_windows()
end

--[[
    是否为 Unix/Linux/macOS
    @return boolean
]]
function _M.is_unix()
    return runtime.is_unix()
end

--[[
    是否为 macOS
    @return boolean
]]
function _M.is_macos()
    return runtime.is_macos()
end

--[[
    是否为 Linux
    @return boolean
]]
function _M.is_linux()
    return runtime.is_linux()
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
