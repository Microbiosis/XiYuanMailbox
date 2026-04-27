--[[
    Large Attachment Utils - Utility Functions
    超大附件工具模块 - 通用工具函数
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    This module provides utility functions for large attachment handling.
    本模块提供大附件处理的工具函数。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
pcall(require, "xiyuan.core.logger")
-- ============================================================================
-- Memory Management / 内存管理
-- ============================================================================
--[[
    Get available memory
    获取可用内存
    @return number, number available memory, total memory (bytes)
]]
local function get_available_memory()
    -- For Unix-like systems / Unix 类系统
    local f = io.popen("free -b 2>/dev/null")
    if f then
        local output = f:read("*a")
        f:close()
        local total, available = output:match("Mem:%s*(%d+)%s*(%d+)")
        if total and available then
            return tonumber(available), tonumber(total)
        end
    end

    -- For Windows / Windows 系统
    local ps_cmd = 'powershell -command "$mem = Get-CimInstance Win32_OperatingSystem; '
        .. '[math]::Floor(($mem.TotalVisibleMemorySize - $mem.FreePhysicalMemory) * 1024); '
        .. '[math]::Floor($mem.TotalVisibleMemorySize * 1024)"'
    f = io.popen(ps_cmd .. " 2>/dev/null")
    if f then
        local output = f:read("*a")
        f:close()
        local used, total = output:match("(%d+).-(%d+)")
        if used and total then
            return tonumber(total) - tonumber(used), tonumber(total)
        end
    end

    -- Fallback: assume 1GB available / 回退：假设 1GB 可用
    return 1024 * 1024 * 1024, 2 * 1024 * 1024 * 1024
end
--[[
    Check if memory is sufficient
    检查内存是否充足
    @param required number required memory (bytes)
    @return boolean, string sufficient, reason
]]
local function check_memory(required)
    local available = get_available_memory()
    local threshold = available * 0.2  -- Keep 20% free / 保持 20% 空闲

    if available - required < threshold then
        return false, "Insufficient memory"
    end

    return true
end
--[[
    Perform memory cleanup
    执行内存清理
    @param logger table logger instance
]]
local function perform_memory_cleanup(logger)
    logger = logger or {
        info = function() end,
        warn = function() end
    }

    -- Force garbage collection / 强制垃圾回收
    collectgarbage("collect")

    local before_mem = collectgarbage("count")
    collectgarbage("stop")
    collectgarbage("collect")
    collectgarbage("restart")
    local after_mem = collectgarbage("count")

    logger.info(string.format("Memory cleanup: %.2f KB -> %.2f KB", before_mem, after_mem))
end
--[[
    Estimate memory usage for file
    估算文件内存使用
    @param file_size number file size (bytes)
    @param chunk_size number chunk size (bytes)
    @return number estimated memory usage (bytes)
]]
local function estimate_memory_usage(file_size, chunk_size)
    -- Estimate: file_size + chunk_size + overhead / 估算：文件大小 + 分块大小 + 开销
    local overhead = 100 * 1024  -- 100KB overhead / 100KB 开销
    return file_size + chunk_size + overhead
end
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique session ID
    生成唯一会话ID
    @param prefix string optional prefix
    @return string session ID
]]
local function generate_session_id(prefix)
    prefix = prefix or "sess"
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    local pid = 0
    -- Get process ID / 获取进程 ID
    if package.config:sub(1, 1) == "/" then  -- Unix
        local f = io.popen("echo $PPID")
        if f then
            pid = tonumber(f:read("*a"):match("%d+")) or 0
            f:close()
        end
    end
    return string.format("%s_%d_%d_%d", prefix, timestamp, pid, random)
end
--[[
    Generate unique file ID
    生成唯一文件ID
    @return string file ID
]]
local function generate_file_id()
    local timestamp = os.time()
    local random = math.random(100000, 999999)
    return string.format("file_%d_%d", timestamp, random)
end
--[[
    Generate unique link ID
    生成唯一链接ID
    @return string link ID
]]
local function generate_link_id()
    local timestamp = os.time()
    local random = math.random(10000000, 99999999)
    -- Use Lua 5.5 bitwise operations / 使用 Lua 5.5 位运算
    local hash = (timestamp & 0xFFFF) ~ (random & 0xFFFF)
    return string.format("link_%x_%d", hash, random)
end
--[[
    Calculate checksum for data
    计算数据校验和
    @param data string data to checksum
    @param algorithm string algorithm (md5, sha1, sha256)
    @return string, string checksum, error
]]
local function calculate_checksum(data, algorithm)
    algorithm = algorithm or "md5"

    if algorithm == "md5" then
        -- Simple MD5 implementation / 简单 MD5 实现
        local md5 = require("resty.md5")
        if md5 then
            local m = md5:new()
            if m then
                m:update(data)
                local digest = m:final()
                return string.format("%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x",
                    digest:byte(1, 16))
            end
        end
        -- Fallback: simple hash / 回退：简单哈希
        local sum = 0
        for i = 1, #data do
            sum = (sum + data:byte(i) * i) % (2^32)
        end
        return string.format("%08x", sum)
    elseif algorithm == "sha256" then
        -- Require OpenSSL or fallback / 需要 OpenSSL 或回退
        local sha256 = require("resty.sha256")
        if sha256 then
            local s = sha256:new()
            s:update(data)
            local digest = s:final()
            return require("ffi").string(digest, 32):gsub(".", function(c)
                return string.format("%02x", c:byte())
            end)
        end
        -- Fallback / 回退
        return calculate_checksum(data, "md5")
    end

    return calculate_checksum(data, "md5")
end
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
local function deep_copy(orig)
    local copy
    if type(orig) == "table" then
        copy = {}
        for orig_key, orig_value in pairs(orig) do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
    else
        copy = orig
    end
    return copy
end
--[[
    Split file path into directory and filename
    分割文件路径为目录和文件名
    @param file_path string file path
    @return string, string directory, filename
]]
local function split_path(file_path)
    local last_sep = file_path:match("^.*()[/\\]")
    if last_sep then
        return file_path:sub(1, last_sep - 1), file_path:sub(last_sep + 1)
    end
    return "", file_path
end
--[[
    Get file extension
    获取文件扩展名
    @param filename string filename
    @return string extension (without dot)
]]
local function get_extension(filename)
    local ext = filename:match("%.([^%.]+)$")
    return ext or ""
end
--[[
    Validate filename
    验证文件名
    @param filename string filename
    @return boolean, string valid, error
]]
local function validate_filename(filename)
    -- Check for empty / 检查是否为空
    if not filename or #filename == 0 then
        return false, "Filename is empty"
    end

    -- Check length / 检查长度
    if #filename > 255 then
        return false, "Filename too long"
    end

    -- Check for invalid characters / 检查非法字符
    local invalid_chars = "[<>:\"|?*]"
    if filename:match(invalid_chars) then
        return false, "Filename contains invalid characters"
    end

    -- Check for reserved names (Windows) / 检查保留名 (Windows)
    local reserved = {
        "CON", "PRN", "AUX", "NUL",
        "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
        "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"
    }
    local name_only = filename:match("^([^%.]+)")
    if name_only then
        name_only = name_only:upper()
        for _, res in ipairs(reserved) do
            if name_only == res then
                return false, "Filename is reserved"
            end
        end
    end

    return true
end
-- ============================================================================
-- Export / 导出
-- ============================================================================
return {
    -- Memory management / 内存管理
    get_available_memory = get_available_memory,
    check_memory = check_memory,
    perform_memory_cleanup = perform_memory_cleanup,
    estimate_memory_usage = estimate_memory_usage,
    -- Utility functions / 工具函数
    generate_session_id = generate_session_id,
    generate_file_id = generate_file_id,
    generate_link_id = generate_link_id,
    calculate_checksum = calculate_checksum,
    deep_copy = deep_copy,
    split_path = split_path,
    get_extension = get_extension,
    validate_filename = validate_filename
}
