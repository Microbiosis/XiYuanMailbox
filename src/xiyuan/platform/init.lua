--[[
    xiyuan.platform
    汐源平台抽象层

    统一 LuaFileSystem + 协程 + Lanes 的跨平台接口

    使用方式:
        local platform = require("xiyuan.platform")
        local fs = platform.fs
        local async = platform.async
]]
local M = {
    version = "1.0.0",
    _components = {}
}
--------------------------------------------------
-- 组件加载
--------------------------------------------------
local function load_component(name, required)
    local ok, component = pcall(require, "xiyuan.platform." .. name)

    if ok then
        _M._components[name] = component
        return component
    end

    if required then
        error("无法加载 xiyuan.platform." .. name .. ": " .. tostring(component))
    end

    return nil
end
--------------------------------------------------
-- 初始化
--------------------------------------------------
-- 强制加载必需组件
function _M.init()
    -- 加载运行时检测（总是需要）
    _M.runtime = load_component("runtime", false)

    -- 加载文件系统（必需）
    _M.fs = load_component("fs", true)

    -- 加载异步层（自动检测可选组件）
    _M.async = load_component("async", false)

    return _M
end
-- 延迟加载
setmetatable(M, {
    __index = function(_, k)
        if k == "fs" then
            return load_component("fs", true)
        elseif k == "async" then
            return load_component("async", false)
        elseif k == "runtime" then
            return load_component("runtime", false)
        elseif k == "path" then
            return load_component("utils.path", false)
        end
        return nil
    end
})
--------------------------------------------------
-- 便捷函数
--------------------------------------------------
--- 检测并报告依赖状态
function _M.diagnose()
    print("========================================")
    print("  汐源平台抽象层 v" .. _M.version .. " 诊断报告")
    print("========================================")

    local runtime = _M.runtime or load_component("runtime", false)

    print("\n[运行环境]")
    print("  操作系统: " .. (runtime and runtime.os() or "未知"))

    print("\n[依赖库]")
    print("  LuaFileSystem: " .. (runtime and runtime.has_lfs() and "✓ 已安装" or "✗ 未安装"))
    print("  LuaLanes:      " .. (runtime and runtime.has_lanes() and "✓ 已安装" or "✗ 未安装"))

    if runtime then
        runtime.diagnose()
    end

    print("\n[可用功能]")
    print("  文件系统:      " .. (_M.fs and "✓" or "✗"))
    print("  异步执行:      " .. (_M.async and "✓" or "✗"))
    print("  路径工具:      " .. (_M.path and "✓" or "✗"))

    print("\n========================================")

    return {
        os = runtime and runtime.os(),
        has_lfs = runtime and runtime.has_lfs(),
        has_lanes = runtime and runtime.has_lanes(),
        fs_loaded = _M.fs ~= nil,
        async_loaded = _M.async ~= nil,
    }
end
--- 初始化（兼容旧API）
_M.init()
return _M
