--[[
    Large Attachment Module - Utility Functions
    超大附件模块 - 工具函数
    Part of large_attachment.lua split
    Author: Microbiosis
]]
-- ============================================================================
-- Requires / 依赖
-- ============================================================================
local const = require("xiyuan.core.large_attachment_constants")
local _M = const._M
local config = const.config
local upload_sessions = const.upload_sessions
local download_links = const.download_links
local UploadStatus = const.UploadStatus
-- ============================================================================
-- Memory Safety Functions / 内存安全函数
-- ============================================================================
--[[
    Check available system memory
    检查可用的系统内存
    @return number Available memory in bytes / 可用内存（字节）
    @return number Total memory in bytes / 总内存（字节）
    Author: Microbiosis (明微)
]]
local function get_available_memory()
    -- Try to use platform module for memory info / 尝试使用platform模块获取内存信息
    local mem_ok, platform_mod = pcall(require, "xiyuan.lib.utils.platform")
    if mem_ok and platform_mod and platform_mod.get_memory_info then
        local mem_info = platform_mod.get_memory_info()
        if mem_info and mem_info.available then
            return mem_info.available, mem_info.total or 0
        end
    end

    -- Fallback: Return conservative estimate / 回退：返回保守估计值
    -- Assume at least 256MB available for safety / 为安全起见，假设至少有256MB可用
    return 256 * 1024 * 1024, 0
end
--[[
    Check if there's enough memory for operation
    检查是否有足够的内存进行操作
    @param required_bytes number Required memory in bytes / 所需内存（字节）
    @param safety_margin number Safety margin ratio (default 0.5) / 安全边际比率（默认0.5）
    @return boolean Has enough memory / 是否有足够内存
    @return string|nil Error message / 错误消息
    Author: Microbiosis (明微)
]]
function _M.check_available_memory(required_bytes, safety_margin)
    safety_margin = safety_margin or 0.5  -- Default: require 50% headroom / 默认：要求50%余量

    -- Validate input / 验证输入
    if not required_bytes or required_bytes <= 0 then
        return true  -- No specific requirement / 无特定要求
    end

    -- Limit maximum request / 限制最大请求
    local max_chunk = config.chunk_size * 10  -- Max 10 chunks in memory at once / 最多同时10个分块在内存中
    if required_bytes > max_chunk then
        return false, "Requested size exceeds maximum chunk limit: " .. max_chunk
    end

    local available = get_available_memory()

    -- Calculate safe limit / 计算安全限制
    local safe_limit = math.floor(available * (1 - safety_margin))

    if required_bytes > safe_limit then
        return false, string.format(
            "Insufficient memory: required %d bytes, safe limit %d bytes, available %d bytes",
            required_bytes, safe_limit, available
        )
    end

    return true
end
--[[
    Cleanup expired upload sessions
    清理过期的上传会话
    @return number Number of sessions cleaned / 清理的会话数
    Author: Microbiosis (明微)
]]
local function cleanup_expired_sessions()
    local count = 0
    local now = os.time()

    for session_id, session in pairs(upload_sessions) do
        if now > session.expires_at then
            -- Check if session is still in progress / 检查会话是否仍在进行中
            if session.status == UploadStatus.PENDING or
               session.status == UploadStatus.UPLOADING then
                -- Only cleanup if not recently updated / 如果最近没有更新则清理
                if now - session.updated_at > config.session_timeout // 2 then
                    upload_sessions[session_id] = nil
                    count = count + 1
                end
            else
                -- Cleanup completed/failed sessions older than timeout / 清理超时后已完成/失败的会话
                upload_sessions[session_id] = nil
                count = count + 1
            end
        end
    end

    return count
end
--[[
    Cleanup expired download links
    清理过期的下载链接
    @return number Number of links cleaned / 清理的链接数
    Author: Microbiosis (明微)
]]
local function cleanup_expired_links()
    local count = 0
    local now = os.time()

    for link_id, link in pairs(download_links) do
        if now > link.expires_at then
            download_links[link_id] = nil
            count = count + 1
        end
    end

    return count
end
--[[
    Perform periodic memory cleanup
    执行定期内存清理
    @return table Cleanup results / 清理结果
    Author: Microbiosis (明微)
]]
function _M.perform_memory_cleanup()
    local results = {
        expired_sessions = cleanup_expired_sessions(),
        expired_links = cleanup_expired_links(),
        timestamp = os.time()
    }

    logger.info(string.format(
        "Memory cleanup completed: %d sessions, %d links",
        results.expired_sessions, results.expired_links
    ))

    return results
end
--[[
    Get recommended chunk size based on available memory
    根据可用内存获取推荐的分块大小
    @return number Recommended chunk size in bytes / 推荐的分块大小（字节）
    Author: Microbiosis (明微)
]]
function _M.get_recommended_chunk_size()
    local available = get_available_memory()

    -- Use 5% of available memory, minimum 1MB, maximum 50MB
    -- 使用可用内存的5%，最小1MB，最大50MB
    local recommended = math.floor(available * 0.05)
    local min_size = 1024 * 1024      -- 1MB
    local max_size = 50 * 1024 * 1024  -- 50MB

    if recommended < min_size then
        return min_size
    elseif recommended > max_size then
        return max_size
    else
        return recommended
    end
end
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique session ID
    生成唯一会话ID
    @return string session ID
]]
--[[
    Generate unique file ID
    生成唯一文件ID
    @return string file ID
]]
--[[
    Generate unique link ID
    生成唯一链接ID
    @return string link ID
]]
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
--[[
    Calculate checksum (simplified MD5)
    计算校验和（简化MD5）
    @param data string data
    @return string checksum
]]
local function calculate_checksum(data)
    -- Simple hash for demo / 简单哈希用于演示
    local sum = 0
    for i = 1, #data do
        sum = (sum + data:byte(i)) % 2147483647
    end
    return string.format("%08x", sum)
end
--[[
    Get file extension
    获取文件扩展名
    @param filename string filename
    @return string extension
]]
local function get_file_extension(filename)
    if type(filename) ~= "string" then
        return ""
    end
    return filename:match("%.([^%.]+)$") or ""
end
--[[
    Get MIME type from extension
    从扩展名获取MIME类型
    @param extension string file extension
    @return string MIME type
]]
local function get_mime_type(extension)
    local mime_types = {
        pdf = "application/pdf",
        doc = "application/msword",
        docx = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        xls = "application/vnd.ms-excel",
        xlsx = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        ppt = "application/vnd.ms-powerpoint",
        pptx = "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        zip = "application/zip",
        rar = "application/x-rar-compressed",
        jpg = "image/jpeg",
        jpeg = "image/jpeg",
        png = "image/png",
        gif = "image/gif",
        mp4 = "video/mp4",
        mp3 = "audio/mpeg",
        txt = "text/plain"
    }
    return mime_types[extension:lower()] or "application/octet-stream"
end
-- ============================================================================
-- Module Initialization / 模块初始化
-- ============================================================================
--[[
    Initialize the large attachment module
    初始化大附件模块
    @param user_config table user configuration
    @return boolean success
]]
function _M.init(user_config)
    config = deep_copy(default_config)
    if user_config and type(user_config) == "table" then
        for k, v in pairs(user_config) do
            if type(v) == "table" then
                config[k] = deep_copy(v)
            else
                config[k] = v
            end
        end
    end

    -- Initialize storage / 初始化存储
    const.upload_sessions = {}
    const.file_metadata = {}
    const.download_links = {}
    upload_sessions = const.upload_sessions
    file_metadata = const.file_metadata
    download_links = const.download_links

    logger.info("Large attachment module initialized")
    return true
end
-- ============================================================================
-- Export utilities / 导出工具函数
-- ============================================================================
return {
    _M = _M,
    -- Memory functions / 内存函数
    get_available_memory = get_available_memory,
    -- Utility functions / 工具函数
    generate_session_id = generate_session_id,
    generate_file_id = generate_file_id,
    generate_link_id = generate_link_id,
    deep_copy = deep_copy,
    calculate_checksum = calculate_checksum,
    get_file_extension = get_file_extension,
    get_mime_type = get_mime_type,
    -- Cleanup functions / 清理函数
    cleanup_expired_sessions = cleanup_expired_sessions,
    cleanup_expired_links = cleanup_expired_links
}
