--[[
    Logger Core Module
    核心常量、工具函数和状态管理
]]
local _M = {
    _VERSION = "1.0",
    _AUTHOR = "Microbiosis"
}

-- ============================================================================
-- Platform Detection / 平台检测
-- ============================================================================

-- ============================================================================
-- Log Levels / 日志级别
-- ============================================================================
_M.LogLevel = {
    DEBUG = 1,
    INFO = 2,
    WARN = 3,
    ERROR = 4,
    FATAL = 5
}
_M.LevelName = {
    [1] = "DEBUG",
    [2] = "INFO",
    [3] = "WARN",
    [4] = "ERROR",
    [5] = "FATAL"
}

-- ============================================================================
-- State Management / 状态管理
-- ============================================================================
local state = {
    config = nil,
    file_handles = {},
    rotation_count = 0
}
_M.state = state

-- ============================================================================
-- Data Dump Utility / 数据导出工具
-- ============================================================================
local function dump_data(data, visited, depth)
    visited = visited or {}
    depth = depth or 0
    if depth > 10 then return "<max_depth>" end
    local t = type(data)
    if t == "nil" then return "nil"
    elseif t == "boolean" then return tostring(data)
    elseif t == "number" then return tostring(data)
    elseif t == "string" then return string.format("%q", data)
    elseif t == "function" then return "<function>"
    elseif t == "cdata" then return "<cdata>"
    elseif t == "userdata" then return "<userdata>"
    elseif t == "thread" then return "<thread>"
    elseif t == "table" then
        if visited[data] then return "<circular>" end
        visited[data] = true
        local indent = string.rep("  ", depth)
        local items = {}
        local meta = getmetatable(data)
        if meta and meta.__pairs then
            for k, v in meta.__pairs(data) do
                local k_str = dump_data(k, visited, depth + 1)
                local v_str = dump_data(v, visited, depth + 1)
                table.insert(items, string.format("[%s] = %s", k_str, v_str))
            end
        else
            for k, v in pairs(data) do
                local k_str = dump_data(k, visited, depth + 1)
                local v_str = dump_data(v, visited, depth + 1)
                table.insert(items, string.format("[%s] = %s", k_str, v_str))
            end
        end
        if #items == 0 then return "{}" end
        return "{\n" .. indent .. "  " .. table.concat(items, ",\n" .. indent .. "  ") .. "\n" .. indent .. "}"
    else return "<unknown>" end
end
_M.dump_data = dump_data

-- ============================================================================
-- Disk Space Checking / 磁盘空间检查
-- ============================================================================
local common = require("xiyuan.lib.utils.common")

local function get_lfs_if_available()
    -- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
    local lfs_ok, lfs = pcall(require, "_lfs")
    if not lfs_ok then
        lfs_ok, lfs = pcall(require, "lfs")
    end
    if not lfs_ok or not lfs then return nil end
    return lfs
end

_M.SEP = package.config:match("^[^\n]*") or
    ((os.getenv("PATH") and os.getenv("PATH"):match(";")) and "\\" or "/")

local function calculate_dir_size(dir)
    local lfs = get_lfs_if_available()
    if not lfs then return 0 end
    local iter_ok, iter, state_var, init_val = pcall(lfs.dir, lfs, dir)
    if not iter_ok or not iter then return 0 end
    local total_size = 0
    for file in iter, state_var, init_val do
        if file and file ~= "." and file ~= ".." then
            local full_path = dir .. _M.SEP .. file
            local ok, attr = pcall(lfs.attributes, lfs, full_path)
            if ok and attr then
                if attr.mode == "file" then
                    total_size = total_size + (attr.size or 0)
                elseif attr.mode == "directory" then
                    total_size = total_size + calculate_dir_size(full_path)
                end
            end
        end
    end
    return total_size
end

function _M.check_disk_space(path)
    local safe_path = common.sanitize_path(path)
    if not safe_path or safe_path == "" then return 1000 end
    local lfs = get_lfs_if_available()
    if lfs then
        local ok = pcall(lfs.attributes, lfs, safe_path, "mode")
        if ok then
            local total_size = calculate_dir_size(safe_path)
            return math.max(1000, 10000 - math.floor(total_size / (1024 * 1024)))
        end
    end
    if _M.SEP == "\\" then
        local drive = safe_path:match("^([A-Za-z]:)")
        if drive then
            local cmd = 'wmic logicaldisk where "DeviceID=\'' .. drive .. '\'" get FreeSpace /format:value'
            local ok, handle = pcall(io.popen, cmd)
            if ok and handle then
                local result = handle:read("*a")
                handle:close()
                local space = tonumber(result:match("%d+"))
                return space or 1000
            end
        end
    else
        local cmd = 'df -m "' .. safe_path .. '" | tail -1 | awk \'{print $4}\''
        local ok, handle = pcall(io.popen, cmd)
        if ok and handle then
            local result = handle:read("*a")
            handle:close()
            local space = tonumber(result:match("%d+"))
            return space or 1000
        end
    end
    return 1000
end

return _M
