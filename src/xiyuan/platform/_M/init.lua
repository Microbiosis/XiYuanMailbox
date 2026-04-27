--[[
    xiyuan.platform
    3合1跨平台方案：LuaFileSystem + LuaLanes + 协程

    统一接口：
    - platform.fs    - 文件系统 (LuaFileSystem)
    - platform.async - 异步并发 (协程/LuaLanes)
    - platform.io    - 标准IO封装

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {
    _VERSION = "1.0.0",
    _DESCRIPTION = "3合1跨平台方案: LuaFileSystem + LuaLanes + 协程"
}

-- ============================================================================
-- Component Cache / 组件缓存
-- ============================================================================
local _components = {}

-- ============================================================================
-- Component Loader / 组件加载器
-- ============================================================================
local function load_component(name, required)
    if _components[name] ~= nil then
        return _components[name]
    end

    local ok, component = pcall(require, "xiyuan.platform." .. name)

    if ok then
        _components[name] = component
        return component
    end

    if required then
        error("无法加载 xiyuan.platform." .. name .. ": " .. tostring(component))
    end

    return nil
end

-- ============================================================================
-- Lazy Loading Metatable / 延迟加载元表
-- ============================================================================
setmetatable(_M, {
    __index = function(_, key)
        if key == "fs" then
            return load_component("fs", true)
        elseif key == "async" then
            return load_component("async", false)
        elseif key == "runtime" then
            return load_component("runtime", true)
        elseif key == "io" then
            return load_component("_M.io", true)
        elseif key == "process" then
            return load_component("process", false)
        elseif key == "path" then
            return load_component("_M.path", false)
        elseif key == "shell" then
            return load_component("_M.shell", false)
        end
        return nil
    end
})

-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
function _M.init()
    -- 强制初始化运行时（总是需要）
    _M.runtime = load_component("runtime", true)

    -- 检测平台能力
    _M.runtime.detect()

    -- 初始化文件系统（必需）
    _M.fs = load_component("fs", true)

    -- 初始化异步层（可选）
    _M.async = load_component("async", false)

    -- 初始化IO封装（必需）
    _M.io = load_component("_M.io", true)

    -- 初始化路径工具（可选）
    _M.path = load_component("_M.path", false)

    -- 初始化Shell工具（可选）
    _M.shell = load_component("_M.shell", false)

    return _M
end

-- ============================================================================
-- Diagnostic Report / 诊断报告
-- ============================================================================
function _M.diagnose()
    local runtime = _M.runtime or load_component("runtime", true)
    runtime.detect()

    print("========================================")
    print("  3合1跨平台方案 诊断报告")
    print("========================================")
    print()
    print("[运行环境]")
    print("  操作系统: " .. runtime.os())
    print("  架构: " .. runtime.arch())
    print("  Lua版本: " .. runtime.lua_version())

    print()
    print("[核心组件]")
    print("  LuaFileSystem: " .. (runtime.has_lfs() and "已安装" or "未安装"))
    print("  LuaLanes:      " .. (runtime.has_lanes() and "已安装" or "未安装"))
    print("  协程:          " .. (runtime.has_coroutine() and "可用" or "不可用"))

    print()
    print("[功能支持]")
    print("  文件系统: " .. (_M.fs and "是" or "否"))
    print("  异步执行: " .. (_M.async and "是" or "否"))
    print("  Shell工具: " .. (_M.shell and "是" or "否"))
    print("  路径工具: " .. (_M.path and "是" or "否"))

    print()
    print("[后端状态]")
    local backend = runtime.async_backend()
    print("  异步后端: " .. (backend or "无可用后端"))

    if runtime.has_lanes() then
        local lanes = runtime.require_lanes()
        local threads = lanes.core_loops and #lanes.core_loops or "?"
        print("  Lanes线程数: " .. threads)
    end

    print()
    print("========================================")

    return {
        os = runtime.os(),
        arch = runtime.arch(),
        has_lfs = runtime.has_lfs(),
        has_lanes = runtime.has_lanes(),
        has_coroutine = runtime.has_coroutine(),
        async_backend = backend,
        fs_available = _M.fs ~= nil,
        async_available = _M.async ~= nil
    }
end

-- ============================================================================
-- Capability Check / 能力检测快捷方法
-- ============================================================================
function _M.has_fs()
    local rt = _M.runtime or load_component("runtime", true)
    return rt.has_lfs()
end

function _M.has_lanes()
    local rt = _M.runtime or load_component("runtime", true)
    return rt.has_lanes()
end

function _M.has_coroutine()
    local rt = _M.runtime or load_component("runtime", true)
    return rt.has_coroutine()
end

function _M.has_async()
    return _M.async ~= nil
end

-- ============================================================================
-- Quick Access Functions / 快捷访问函数
-- ============================================================================
--- 读取文件
_M.read = function(path)
    return _M.fs.read(path)
end

--- 写入文件
_M.write = function(path, content)
    return _M.fs.write(path, content)
end

--- 追加文件
_M.append = function(path, content)
    return _M.fs.append(path, content)
end

--- 检查存在
_M.exists = function(path)
    return _M.fs.exists(path)
end

--- 检查目录
_M.isdir = function(path)
    return _M.fs.isdir(path)
end

--- 创建目录
_M.mkdir = function(path, recursive)
    return _M.fs.mkdir(path, recursive)
end

--- 删除文件
_M.remove = function(path)
    return _M.fs.remove(path)
end

--- 移动/重命名
_M.rename = function(src, dst)
    return _M.fs.rename(src, dst)
end

--- 异步sleep
_M.sleep = function(seconds)
    if _M.async and _M.async.sleep then
        return _M.async.sleep(seconds)
    end
    -- Fallback: 使用 os.execute
    if package.config:sub(1,1) == "\\" then
        os.execute("ping -n " .. (seconds + 1) .. " 127.0.0.1 > NUL 2>&1")
    else
        os.execute("sleep " .. seconds)
    end
end

--- 创建异步任务
_M.async_task = function(fn, opts)
    if not _M.async then
        error("异步模块不可用")
    end
    return _M.async.task(fn, opts)
end

--- 提交异步任务
_M.submit = function(task, callback, backend)
    if not _M.async then
        error("异步模块不可用")
    end
    return _M.async.submit(task, callback, backend)
end

-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
