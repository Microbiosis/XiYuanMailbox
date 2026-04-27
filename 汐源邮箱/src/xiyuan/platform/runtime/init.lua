--[[
    运行时检测模块
    检测平台能力和可用后端

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local runtime = {
    detected = false,
    capabilities = {},
    platform = {},
}
--[[
    检测所有运行时能力
]]
function _M.detect()
    if _M.detected then
        return
    end

    -- 检测操作系统
    runtime:_detect_os()

    -- 检测架构
    runtime:_detect_arch()

    -- 检测Lua版本
    runtime:_detect_lua()

    -- 检测文件系统后端
    runtime:_detect_fs()

    -- 检测异步后端
    runtime:_detect_async()

    _M.detected = true
end
--[[
    检测操作系统
]]
function _M._detect_os()
    local os_name = _G.jit and _G.jit.os or nil

    if not os_name then
        if package.config:sub(1,1) == "\\" then
            os_name = "Windows"
        elseif package.config:sub(1,1) == "/" then
            local f = io.popen("uname -s 2>/dev/null")
            if f then
                os_name = f:read("*a"):gsub("%s+", "")
                f:close()
            end
        end
    end

    if not os_name then
        os_name = "Unknown"
    end

    -- 规范化操作系统名称
    local normalized_os = {
        Windows = "windows",
        Linux = "linux",
        OSX = "macos",
        MacOS = "macos",
        BSD = "bsd",
        POSIX = "posix",
    }

    _M.platform.os = normalized_os[os_name] or string.lower(os_name)
    _M.platform.is_windows = _M.platform.os == "windows"
    _M.platform.is_linux = _M.platform.os == "linux"
    _M.platform.is_macos = _M.platform.os == "macos"
    _M.platform.is_unix = not _M.platform.is_windows
end
--[[
    检测CPU架构
]]
function _M._detect_arch()
    local arch = _G.jit and _G.jit.arch or nil

    if not arch then
        if _M.platform.is_windows then
            arch = os.getenv("PROCESSOR_ARCHITECTURE")
        else
            local f = io.popen("uname -m 2>/dev/null")
            if f then
                arch = f:read("*a"):gsub("%s+", "")
                f:close()
            end
        end
    end

    if not arch then
        arch = "unknown"
    end

    -- 规范化架构名称
    local normalized_arch = {
        x64 = "x86_64",
        x86_64 = "x86_64",
        amd64 = "x86_64",
        x86 = "x86",
        i386 = "x86",
        i686 = "x86",
        arm64 = "arm64",
        aarch64 = "arm64",
        armv7 = "arm",
        arm = "arm",
        ppc64 = "ppc64",
        ppc = "ppc",
    }

    _M.platform.arch = normalized_arch[arch] or arch
    _M.platform.is_64bit = arch:find("64") ~= nil
end
--[[
    检测Lua版本
]]
function _M._detect_lua()
    -- 检测LuaJIT
    if _G.jit then
        _M.platform.lua_version = "LuaJIT " .. (_G.jit.version or "")
        _M.platform.lua_type = "luajit"
        _M.platform.lua_version_major = "5.1"  -- LuaJIT兼容5.1
        _M.capabilities.jit = true
    else
        -- 检测标准Lua版本
        local version = _VERSION or ""
        _M.platform.lua_version = version
        _M.platform.lua_type = "lua"

        if version:find("5.4") then
            _M.platform.lua_version_major = "5.4"
        elseif version:find("5.3") then
            _M.platform.lua_version_major = "5.3"
        elseif version:find("5.2") then
            _M.platform.lua_version_major = "5.2"
        elseif version:find("5.1") then
            _M.platform.lua_version_major = "5.1"
        else
            _M.platform.lua_version_major = "unknown"
        end

        _M.capabilities.jit = false
    end

    -- 检测协程支持
    _M.capabilities.coroutine = true  -- Lua内置支持

    -- 检测位运算
    if _M.platform.lua_version_major >= "5.3" then
        _M.capabilities.bit32 = true
    else
        _M.capabilities.bit32 = false
    end
end
--[[
    检测文件系统后端
]]
function _M._detect_fs()
    -- 尝试加载LuaFileSystem
    local lfs_ok, lfs = pcall(require, "lfs")
    if lfs_ok then
        _M.capabilities.lfs = true
        _M.capabilities.lfs_version = lfs._VERSION or "unknown"
    else
        _M.capabilities.lfs = false
        _M.capabilities.lfs_version = nil
    end

    -- 尝试加载luv（libuv绑定）
    local luv_ok, luv = pcall(require, "luv")
    if luv_ok then
        _M.capabilities.luv = true
        _M.capabilities.luv_version = luv.version()
    else
        _M.capabilities.luv = false
        _M.capabilities.luv_version = nil
    end
end
--[[
    检测异步后端
]]
function _M._detect_async()
    -- 协程始终可用
    _M.capabilities.coroutine_async = true

    -- 尝试加载LuaLanes
    local lanes_ok, lanes = pcall(require, "lanes")
    if lanes_ok then
        _M.capabilities.lanes = true
        _M.capabilities.lanes_version = lanes.lanes_version and lanes.lanes_version() or "unknown"
        _M.capabilities.lanes_threads = lanes.core_loops and #lanes.core_loops or 4
    else
        _M.capabilities.lanes = false
        _M.capabilities.lanes_version = nil
        _M.capabilities.lanes_threads = 0
    end

    -- 尝试加载OpenResty/LuaJIT的协程池
    if package.loaded["resty.core"] then
        _M.capabilities.openresty = true
    else
        _M.capabilities.openresty = false
    end
end
--[[
    检查是否具有指定能力
    @param capability string 能力名称
    @return boolean
]]
function _M.has(capability)
    if not _M.detected then
        _M.detect()
    end
    return _M.capabilities[capability] == true
end
--[[
    获取文件系统后端
    @return string "lfs" | "luv" | nil
]]
function _M.fs_backend()
    if _M.has("lfs") then
        return "lfs"
    elseif _M.has("luv") then
        return "luv"
    end
    return nil
end
--[[
    获取异步后端
    @return string "coroutine" | "lanes" | nil
]]
function _M.async_backend()
    if _M.has("lanes") then
        return "lanes"
    elseif _M.has("coroutine_async") then
        return "coroutine"
    end
    return nil
end
--[[
    获取操作系统
    @return string "windows" | "linux" | "macos" | ...
]]
function _M.os()
    if not _M.detected then
        _M.detect()
    end
    return _M.platform.os
end
--[[
    获取CPU架构
    @return string "x86_64" | "arm64" | ...
]]
function _M.arch()
    if not _M.detected then
        _M.detect()
    end
    return _M.platform.arch
end
--[[
    获取Lua版本
    @return string
]]
function _M.lua_version()
    if not _M.detected then
        _M.detect()
    end
    return _M.platform.lua_version
end
--[[
    获取所有平台信息
    @return table
]]
function _M.info()
    if not _M.detected then
        _M.detect()
    end

    return {
        platform = _M.platform,
        capabilities = _M.capabilities,
        fs_backend = _M.fs_backend(),
        async_backend = _M.async_backend(),
    }
end
--[[
    获取推荐配置
    @return table 配置表
]]
function _M.recommended_config()
    if not _M.detected then
        _M.detect()
    end

    local config = {
        fs = {
            backend = _M.fs_backend() or "none",
        },
        async = {
            io_pool_size = 10,
            cpu_pool_size = _M.has("lanes") and
                math.min(_M.capabilities.lanes_threads, 8) or 0,
            backend = _M.async_backend() or "none",
        },
        platform = _M.platform,
    }

    -- 根据平台调整
    if _M.platform.is_windows then
        config.path_separator = "\\"
    else
        config.path_separator = "/"
    end

    -- 根据CPU核心数调整
    if _M.platform.is_linux then
        local f = io.popen("nproc 2>/dev/null")
        if f then
            local nproc = tonumber(f:read("*a"))
            f:close()
            if nproc then
                config.cpu_cores = nproc
                config.async.cpu_pool_size = math.min(nproc, 8)
            end
        end
    end

    return config
end
--[[
    检查兼容性
    @param requirements table 需求表
    @return boolean, string 是否兼容及原因
]]
function _M.check_compatibility(requirements)
    requirements = requirements or {}

    if requirements.lua_version then
        if _M.platform.lua_version_major ~= requirements.lua_version then
            return false, string.format(
                "需要Lua %s，当前为%s",
                requirements.lua_version,
                _M.platform.lua_version
            )
        end
    end

    if requirements.lfs and not _M.has("lfs") then
        return false, "需要LuaFileSystem支持"
    end

    if requirements.lanes and not _M.has("lanes") then
        return false, "需要LuaLanes支持"
    end

    if requirements.os then
        local os_match = false
        for _, os in ipairs(requirements.os) do
            if _M.platform.os == os then
                os_match = true
                break
            end
        end
        if not os_match then
            return false, string.format(
                "不支持的操作系统: %s（支持: %s）",
                _M.platform.os,
                table.concat(requirements.os, ", ")
            )
        end
    end

    return true, "兼容"
end
return _M
