--[[
    Large Attachment Module - Large File Handling & Cloud Storage
    超大附件模块 - 大文件处理与云存储
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides large file handling including chunked upload, cloud storage link
    generation, download link expiration management, upload progress tracking,
    and resume interrupted transfers.
    提供大文件处理，包括分块上传、云存储链接生成、下载链接过期管理、
    上传进度追踪和断点续传支持。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- Upload status / 上传状态
local UploadStatus = {
    PENDING = "pending",           -- Waiting to start / 等待开始
    UPLOADING = "uploading",       -- Currently uploading / 上传中
    PAUSED = "paused",             -- Paused / 已暂停
    COMPLETED = "completed",       -- Upload completed / 上传完成
    FAILED = "failed",             -- Upload failed / 上传失败
    CANCELLED = "cancelled"        -- Cancelled / 已取消
}
-- Storage provider types / 存储提供商类型
local StorageProvider = {
    LOCAL = "local",             -- Local storage / 本地存储
    S3 = "s3",                   -- Amazon S3 / S3云存储
    OSS = "oss",                 -- Alibaba OSS / 阿里云OSS
    GCS = "gcs",                 -- Google Cloud Storage / 谷歌云存储
    AZURE = "azure",             -- Azure Blob Storage / Azure存储
    CUSTOM = "custom"            -- Custom storage / 自定义存储
}
-- Link type / 链接类型
local LinkType = {
    DIRECT = "direct",           -- Direct download link / 直接下载链接
    SHARE = "share",              -- Share link / 分享链接
    PREVIEW = "preview"           -- Preview link / 预览链接
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    UploadStatus = UploadStatus,
    StorageProvider = StorageProvider,
    LinkType = LinkType
}
-- Default configuration / 默认配置
local default_config = {
    -- Enable large attachment handling / 启用大附件处理
    enabled = true,
    -- Chunk size in bytes / 分块大小（字节）
    chunk_size = 5 * 1024 * 1024,  -- 5MB
    -- Maximum file size in bytes / 最大文件大小（字节）
    max_file_size = 2 * 1024 * 1024 * 1024,  -- 2GB
    -- Maximum upload sessions / 最大上传会话数
    max_upload_sessions = 10,
    -- Default link expiration in seconds / 默认链接过期时间（秒）
    default_expiration = 7 * 24 * 60 * 60,  -- 7 days
    -- Minimum link expiration in seconds / 最小链接过期时间（秒）
    min_expiration = 60,  -- 1 minute
    -- Maximum link expiration in seconds / 最大链接过期时间（秒）
    max_expiration = 30 * 24 * 60 * 60,  -- 30 days
    -- Enable resumable uploads / 启用可恢复上传
    enable_resume = true,
    -- Upload session timeout in seconds / 上传会话超时（秒）
    session_timeout = 24 * 60 * 60,  -- 24 hours
    -- Storage provider / 存储提供商
    storage_provider = StorageProvider.LOCAL,
    -- Storage path / 存储路径
    storage_path = "./data/attachments",
    -- Cloud storage config / 云存储配置
    cloud_config = {
        provider = StorageProvider.LOCAL,
        bucket = "",
        region = "",
        access_key = "",
        secret_key = ""
    },
    -- Enable virus scan / 启用病毒扫描
    enable_virus_scan = false,
    -- Enable compression / 启用压缩
    enable_compression = false,
    -- Compression threshold in bytes / 压缩阈值（字节）
    compression_threshold = 1024 * 1024,  -- 1MB
    -- Base URL for download links / 下载链接基础URL
    base_url = "https://mail.xiyuan.io/download/",
    -- Maximum concurrent chunks / 最大并发分块数
    max_concurrent_chunks = 3,
    -- Retry attempts / 重试次数
    max_retries = 3,
    -- Retry delay in seconds / 重试延迟（秒）
    retry_delay = 5
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Upload sessions / 上传会话
local upload_sessions = {}
-- File metadata / 文件元数据
local file_metadata = {}
-- Download links / 下载链接
local download_links = {}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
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
local function generate_session_id()
    local timestamp = os.time()
    local random = math.random(100000, 999999)
    return string.format("upl_%d_%s", timestamp, random)
end
--[[
    Generate unique file ID
    生成唯一文件ID
    @return string file ID
]]
local function generate_file_id()
    local timestamp = os.time()
    local random = math.random(100000, 999999)
    return string.format("file_%d_%s", timestamp, random)
end
--[[
    Generate unique link ID
    生成唯一链接ID
    @return string link ID
]]
local function generate_link_id()
    local random = {}
    for _ = 1, 16 do
        table.insert(random, string.format("%02x", math.random(0, 255)))
    end
    return table.concat(random, "")
end
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end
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
    upload_sessions = {}
    file_metadata = {}
    download_links = {}

    logger.info("Large attachment module initialized")
    return true
end
-- ============================================================================
-- Upload Session Management / 上传会话管理
-- ============================================================================
--[[
    Initialize upload session
    初始化上传会话
    @param file_info table file information
    @param options table upload options
    @return string, table session ID, error
]]
function _M.init_upload(file_info, options)
    options = options or {}

    -- Validate file info / 验证文件信息
    if not file_info.filename then
        return nil, error_codes.new("ATT_001", "Filename is required")
    end

    if not file_info.size or file_info.size <= 0 then
        return nil, error_codes.new("ATT_002", "File size must be greater than 0")
    end

    if file_info.size > config.max_file_size then
        return nil, error_codes.new("ATT_003", "File size exceeds maximum", {
            size = file_info.size,
            max = config.max_file_size
        })
    end

    -- Check session limit / 检查会话限制
    local active_sessions = 0
    for _, session in pairs(upload_sessions) do
        if session.status == UploadStatus.UPLOADING or session.status == UploadStatus.PENDING then
            active_sessions = active_sessions + 1
        end
    end
    if active_sessions >= config.max_upload_sessions then
        return nil, error_codes.new("ATT_004", "Maximum upload sessions reached", {
            limit = config.max_upload_sessions
        })
    end

    -- Calculate chunks / 计算分块
    local chunk_size = options.chunk_size or config.chunk_size
    local total_chunks = math.ceil(file_info.size / chunk_size)

    -- Generate session / 生成会话
    local session_id = generate_session_id()
    local file_id = generate_file_id()

    local session = {
        session_id = session_id,
        file_id = file_id,
        filename = file_info.filename,
        size = file_info.size,
        mime_type = file_info.mime_type or get_mime_type(get_file_extension(file_info.filename)),
        chunk_size = chunk_size,
        total_chunks = total_chunks,
        uploaded_chunks = {},
        uploaded_bytes = 0,
        status = UploadStatus.PENDING,
        created_at = os.time(),
        updated_at = os.time(),
        expires_at = os.time() + config.session_timeout,
        account_id = options.account_id,
        metadata = file_info.metadata or {},
        checksum = nil,
        storage_provider = options.storage_provider or config.storage_provider,
        storage_path = nil,
        error = nil,
        retry_count = 0
    }

    -- Initialize chunk tracking / 初始化分块追踪
    for i = 1, total_chunks do
        session.uploaded_chunks[i] = false
    end

    -- Store session / 存储会话
    upload_sessions[session_id] = session

    logger.info(string.format("Upload session initialized: %s for file %s", session_id, file_info.filename))
    return session_id, nil
end
--[[
    Get upload session
    获取上传会话
    @param session_id string session ID
    @return table, nil session data or nil
]]
function _M.get_session(session_id)
    return upload_sessions[session_id]
end
--[[
    Update session status
    更新会话状态
    @param session_id string session ID
    @param status string new status
    @param error_msg string optional error message
    @return boolean success
]]
function _M.update_session_status(session_id, status, error_msg)
    local session = upload_sessions[session_id]
    if not session then
        return false
    end

    session.status = status
    session.updated_at = os.time()

    if error_msg then
        session.error = error_msg
    end

    return true
end
-- ============================================================================
-- Chunk Upload / 分块上传
-- ============================================================================
--[[
    Upload chunk
    上传分块
    @param session_id string session ID
    @param chunk_index number chunk index (1-based)
    @param chunk_data string chunk data
    @param storage_handler function storage handler
    @return boolean, string, table success, error, chunk result
]]
function _M.upload_chunk(session_id, chunk_index, chunk_data, storage_handler)
    local session = upload_sessions[session_id]
    if not session then
        return false, "Session not found"
    end

    -- Validate chunk index / 验证分块索引
    if chunk_index < 1 or chunk_index > session.total_chunks then
        return false, "Invalid chunk index"
    end

    -- Check if already uploaded / 检查是否已上传
    if session.uploaded_chunks[chunk_index] then
        return true, "Chunk already uploaded", {chunk_index = chunk_index, skipped = true}
    end

    -- Update status / 更新状态
    session.status = UploadStatus.UPLOADING

    -- Calculate chunk checksum / 计算分块校验和

    -- Upload to storage / 上传到存储
    local chunk_path = string.format("chunks/%s/%d", session.file_id, chunk_index)

    if storage_handler then
        local success, err = storage_handler:put_object(chunk_path, chunk_data, {
            content_type = "application/octet-stream"
        })
        if not success then
            session.retry_count = session.retry_count + 1
            if session.retry_count >= config.max_retries then
                session.status = UploadStatus.FAILED
                session.error = err
            end
            return false, err
        end
    end

    -- Mark chunk as uploaded / 标记分块已上传
    session.uploaded_chunks[chunk_index] = true
    session.uploaded_bytes = session.uploaded_bytes + #chunk_data
    session.checksum = calculate_checksum((session.checksum or "") .. chunk_data)
    session.updated_at = os.time()
    session.retry_count = 0

    logger.debug(string.format("Chunk %d uploaded for session %s", chunk_index, session_id))

    -- Check if complete / 检查是否完成
    local complete, missing = _M.check_upload_complete(session_id)
    if complete then
        return true, "All chunks uploaded", {chunk_index = chunk_index, complete = true, missing = missing}
    end

    local progress = session.uploaded_bytes / session.size
    return true, "Chunk uploaded", {chunk_index = chunk_index, complete = false, progress = progress}
end
--[[
    Get upload progress
    获取上传进度
    @param session_id string session ID
    @return table progress info
]]
function _M.get_progress(session_id)
    local session = upload_sessions[session_id]
    if not session then
        return nil
    end

    local uploaded_count = 0
    for _, uploaded in pairs(session.uploaded_chunks) do
        if uploaded then
            uploaded_count = uploaded_count + 1
        end
    end

    return {
        session_id = session_id,
        filename = session.filename,
        size = session.size,
        uploaded_bytes = session.uploaded_bytes,
        uploaded_chunks = uploaded_count,
        total_chunks = session.total_chunks,
        progress_percent = ((session.uploaded_bytes // session.size) * 100),
        status = session.status,
        created_at = session.created_at,
        updated_at = session.updated_at
    }
end
--[[
    Check if upload is complete
    检查上传是否完成
    @param session_id string session ID
    @return boolean, table is complete, missing chunks
]]
function _M.check_upload_complete(session_id)
    local session = upload_sessions[session_id]
    if not session then
        return false, {}
    end

    local missing = {}
    for i = 1, session.total_chunks do
        if not session.uploaded_chunks[i] then
            table.insert(missing, i)
        end
    end

    return #missing == 0, missing
end
-- ============================================================================
-- Upload Completion / 上传完成
-- ============================================================================
--[[
    Complete upload
    完成上传
    @param session_id string session ID
    @param storage_handler function storage handler
    @param merge_handler function merge handler
    @return boolean, string, table success, error, file result
]]
function _M.complete_upload(session_id, storage_handler, merge_handler)
    local session = upload_sessions[session_id]
    if not session then
        return false, "Session not found"
    end

    -- Check if all chunks uploaded / 检查所有分块是否已上传
    local complete, missing = _M.check_upload_complete(session_id)
    if not complete then
        return false, "Upload incomplete", {missing_chunks = missing}
    end

    -- Merge chunks / 合并分块
    local file_path = string.format("files/%s/%s", session.file_id, session.filename)

    if merge_handler then
        local success, err = merge_handler(session, file_path, storage_handler)
        if not success then
            session.status = UploadStatus.FAILED
            session.error = err
            return false, err
        end
    else
        -- Default merge implementation / 默认合并实现
        -- In production, this would assemble the file from chunks
        -- 生产环境中，这会将文件从分块组装起来
        session.storage_path = file_path
    end

    -- Create file metadata / 创建文件元数据
    local file_id = session.file_id
    file_metadata[file_id] = {
        file_id = file_id,
        filename = session.filename,
        size = session.size,
        mime_type = session.mime_type,
        checksum = session.checksum,
        storage_path = session.storage_path,
        storage_provider = session.storage_provider,
        created_at = os.time(),
        account_id = session.account_id,
        download_count = 0,
        metadata = session.metadata
    }

    -- Update session status / 更新会话状态
    session.status = UploadStatus.COMPLETED
    session.updated_at = os.time()

    logger.info(string.format("Upload completed: %s (%s)", session_id, session.filename))

    return true, "Upload completed", {
        file_id = file_id,
        filename = session.filename,
        size = session.size,
        checksum = session.checksum
    }
end
--[[
    Cancel upload
    取消上传
    @param session_id string session ID
    @param storage_handler function storage handler
    @return boolean, string success, error
]]
function _M.cancel_upload(session_id, storage_handler)
    local session = upload_sessions[session_id]
    if not session then
        return false, "Session not found"
    end

    -- Delete uploaded chunks / 删除已上传的分块
    if storage_handler then
        for i = 1, session.total_chunks do
            if session.uploaded_chunks[i] then
                local chunk_path = string.format("chunks/%s/%d", session.file_id, i)
                storage_handler:delete_object(chunk_path)
            end
        end
    end

    -- Clean up session / 清理会话
    session.status = UploadStatus.CANCELLED
    session.updated_at = os.time()

    logger.info(string.format("Upload cancelled: %s", session_id))
    return true
end
-- ============================================================================
-- Resume Upload / 恢复上传
-- ============================================================================
--[[
    Resume upload session
    恢复上传会话
    @param session_id string session ID
    @param storage_handler function storage handler
    @return boolean, string, table success, error, progress
]]
function _M.resume_upload(session_id, storage_handler)
    if not config.enable_resume then
        return false, "Resume not enabled"
    end

    local session = upload_sessions[session_id]
    if not session then
        return false, "Session not found"
    end

    -- Check if resumable / 检查是否可恢复
    if session.status == UploadStatus.COMPLETED then
        return false, "Upload already completed"
    end

    if session.status == UploadStatus.CANCELLED then
        return false, "Upload was cancelled"
    end

    -- Check expiration / 检查过期
    if os.time() > session.expires_at then
        session.status = UploadStatus.EXPIRED
        return false, "Upload session expired"
    end

    -- Get missing chunks / 获取缺失的分块
    local complete, missing = _M.check_upload_complete(session_id)

    if complete then
        -- All chunks present, complete upload / 所有分块都存在，完成上传
        return _M.complete_upload(session_id, storage_handler)
    end

    -- Update status / 更新状态
    session.status = UploadStatus.UPLOADING
    session.updated_at = os.time()

    -- Find valid chunks on storage / 在存储中查找有效分块
    if storage_handler then
        local valid_chunks = {}
        for _, chunk_index in ipairs(missing) do
            local chunk_path = string.format("chunks/%s/%d", session.file_id, chunk_index)
            local exists = storage_handler:object_exists(chunk_path)
            if exists then
                session.uploaded_chunks[chunk_index] = true
                table.insert(valid_chunks, chunk_index)
            end
        end

        -- Recalculate uploaded bytes / 重新计算已上传字节
        session.uploaded_bytes = 0
        for i = 1, session.total_chunks do
            if session.uploaded_chunks[i] then
                session.uploaded_bytes = session.uploaded_bytes + session.chunk_size
            end
        end
        -- Adjust for last chunk / 调整最后分块
        local remainder = session.size % session.chunk_size
        if remainder > 0 and session.uploaded_chunks[session.total_chunks] then
            session.uploaded_bytes = session.uploaded_bytes - session.chunk_size + remainder
        end
    end

    -- Get new missing chunks / 获取新的缺失分块
    _, missing = _M.check_upload_complete(session_id)

    logger.info(string.format("Upload resumed: %s, %d chunks remaining", session_id, #missing))

    return true, "Upload resumed", {
        missing_chunks = missing,
        progress = _M.get_progress(session_id)
    }
end
-- ============================================================================
-- Download Link Management / 下载链接管理
-- ============================================================================
--[[
    Create download link
    创建下载链接
    @param file_id string file ID
    @param options table link options
    @return string, table link ID, error
]]
function _M.create_download_link(file_id, options)
    options = options or {}

    local file = file_metadata[file_id]
    if not file then
        return nil, error_codes.new("ATT_005", "File not found", {file_id = file_id})
    end

    -- Calculate expiration / 计算过期时间
    local expiration = options.expiration or config.default_expiration
    if expiration < config.min_expiration then
        expiration = config.min_expiration
    elseif expiration > config.max_expiration then
        expiration = config.max_expiration
    end

    -- Generate link / 生成链接
    local link_id = generate_link_id()
    local link = {
        link_id = link_id,
        file_id = file_id,
        filename = file.filename,
        size = file.size,
        mime_type = file.mime_type,
        link_type = options.link_type or LinkType.DIRECT,
        expires_at = os.time() + expiration,
        created_at = os.time(),
        download_count = 0,
        max_downloads = options.max_downloads,
        password = options.password,
        require_auth = options.require_auth or false,
        metadata = options.metadata or {}
    }

    -- Generate URL / 生成URL
    link.url = config.base_url .. link_id

    download_links[link_id] = link

    logger.info(string.format("Download link created: %s for file %s", link_id, file_id))
    return link_id, nil
end
--[[
    Get download link info
    获取下载链接信息
    @param link_id string link ID
    @return table, nil link info or nil
]]
function _M.get_link_info(link_id)
    local link = download_links[link_id]
    if not link then
        return nil
    end

    -- Check expiration / 检查过期
    if os.time() > link.expires_at then
        return nil, "Link expired"
    end

    return link
end
--[[
    Validate download link
    验证下载链接
    @param link_id string link ID
    @param options table validation options
    @return boolean, string, table success, error, file data
]]
function _M.validate_link(link_id, options)
    options = options or {}

    local link = download_links[link_id]
    if not link then
        return false, "Link not found"
    end

    -- Check expiration / 检查过期
    if os.time() > link.expires_at then
        return false, "Link expired"
    end

    -- Check download limit / 检查下载次数限制
    if link.max_downloads and link.download_count >= link.max_downloads then
        return false, "Download limit reached"
    end

    -- Check password / 检查密码
    if link.password and options.password ~= link.password then
        return false, "Invalid password"
    end

    -- Check authentication / 检查认证
    if link.require_auth and not options.authenticated then
        return false, "Authentication required"
    end

    -- Get file / 获取文件
    local file = file_metadata[link.file_id]
    if not file then
        return false, "File not found"
    end

    return true, nil, {
        file_id = file.file_id,
        filename = file.filename,
        size = file.size,
        mime_type = file.mime_type,
        checksum = file.checksum,
        storage_path = file.storage_path
    }
end
--[[
    Record download
    记录下载
    @param link_id string link ID
    @return boolean success
]]
function _M.record_download(link_id)
    local link = download_links[link_id]
    if not link then
        return false
    end

    link.download_count = link.download_count + 1

    -- Update file metadata / 更新文件元数据
    local file = file_metadata[link.file_id]
    if file then
        file.download_count = (file.download_count or 0) + 1
    end

    return true
end
--[[
    Delete download link
    删除下载链接
    @param link_id string link ID
    @return boolean success
]]
function _M.delete_link(link_id)
    download_links[link_id] = nil
    return true
end
--[[
    List download links for file
    列出文件的下载链接
    @param file_id string file ID
    @return table list of links
]]
function _M.list_links(file_id)
    local links = {}

    for _, link in pairs(download_links) do
        if link.file_id == file_id then
            table.insert(links, {
                link_id = link.link_id,
                url = link.url,
                link_type = link.link_type,
                expires_at = link.expires_at,
                download_count = link.download_count,
                max_downloads = link.max_downloads,
                created_at = link.created_at
            })
        end
    end

    return links
end
-- ============================================================================
-- File Management / 文件管理
-- ============================================================================
--[[
    Get file metadata
    获取文件元数据
    @param file_id string file ID
    @return table, nil file metadata or nil
]]
function _M.get_file(file_id)
    return file_metadata[file_id]
end
--[[
    List files for account
    列出账户的文件
    @param account_id string account ID
    @param filters table filters
    @param pagination table pagination
    @return table list of files, total count
]]
function _M.list_files(account_id, filters, pagination)
    filters = filters or {}
    pagination = pagination or {}

    local offset = pagination.offset or 0
    local limit = pagination.limit or 50

    local results = {}

    for _, file in pairs(file_metadata) do
        local match = true

        -- Filter by account / 按账户过滤
        if account_id then
            match = match and file.account_id == account_id
        end

        -- Filter by filename pattern / 按文件名模式过滤
        if filters.filename_pattern then
            match = match and file.filename:find(filters.filename_pattern, 1, true)
        end

        -- Filter by MIME type / 按MIME类型过滤
        if filters.mime_type then
            match = match and file.mime_type == filters.mime_type
        end

        if match then
            table.insert(results, file)
        end
    end

    -- Sort by created_at / 按创建时间排序
    table.sort(results, function(a, b)
        return a.created_at > b.created_at
    end)

    local total = #results

    -- Apply pagination / 应用分页
    local page = {}
    for i = offset + 1, math.min(offset + limit, total) do
        table.insert(page, results[i])
    end

    return page, total
end
--[[
    Delete file
    删除文件
    @param file_id string file ID
    @param storage_handler function storage handler
    @return boolean, string success, error
]]
function _M.delete_file(file_id, storage_handler)
    local file = file_metadata[file_id]
    if not file then
        return false, "File not found"
    end

    -- Delete from storage / 从存储删除
    if storage_handler and file.storage_path then
        local success, err = storage_handler:delete_object(file.storage_path)
        if not success then
            return false, err
        end
    end

    -- Delete metadata / 删除元数据
    file_metadata[file_id] = nil

    -- Delete associated links / 删除关联链接
    for link_id, link in pairs(download_links) do
        if link.file_id == file_id then
            download_links[link_id] = nil
        end
    end

    logger.info(string.format("File deleted: %s", file_id))
    return true
end
-- ============================================================================
-- Cleanup / 清理
-- ============================================================================
--[[
    Clean up expired sessions
    清理过期的会话
    @param storage_handler function storage handler
    @return number sessions cleaned
]]
function _M.cleanup_expired_sessions(storage_handler)
    local now = os.time()
    local cleaned = 0

    for session_id, session in pairs(upload_sessions) do
        if session.expires_at < now then
            -- Cancel upload / 取消上传
            _M.cancel_upload(session_id, storage_handler)
            upload_sessions[session_id] = nil
            cleaned = cleaned + 1
        end
    end

    return cleaned
end
--[[
    Clean up expired links
    清理过期的链接
    @return number links cleaned
]]
function _M.cleanup_expired_links()
    local now = os.time()
    local cleaned = 0

    for link_id, link in pairs(download_links) do
        if link.expires_at < now then
            download_links[link_id] = nil
            cleaned = cleaned + 1
        end
    end

    return cleaned
end
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
--[[
    Get attachment statistics
    获取附件统计
    @param account_id string optional account ID
    @return table statistics
]]
function _M.get_statistics(account_id)
    local stats = {
        total_files = 0,
        total_size = 0,
        total_downloads = 0,
        active_uploads = 0,
        by_mime_type = {},
        largest_files = {},
        most_downloaded = {}
    }

    local files_list = {}

    for _, file in pairs(file_metadata) do
        if not account_id or file.account_id == account_id then
            stats.total_files = stats.total_files + 1
            stats.total_size = stats.total_size + file.size
            stats.total_downloads = stats.total_downloads + (file.download_count or 0)

            -- Count by MIME type / 按MIME类型统计
            local mime_type = file.mime_type or "unknown"
            stats.by_mime_type[mime_type] = (stats.by_mime_type[mime_type] or 0) + 1

            table.insert(files_list, {
                file_id = file.file_id,
                filename = file.filename,
                size = file.size,
                download_count = file.download_count or 0,
                created_at = file.created_at
            })
        end
    end

    -- Sort and get largest / 排序并获取最大的
    table.sort(files_list, function(a, b) return a.size > b.size end)
    for i = 1, math.min(10, #files_list) do
        table.insert(stats.largest_files, files_list[i])
    end

    -- Sort and get most downloaded / 排序并获取下载最多的
    table.sort(files_list, function(a, b) return a.download_count > b.download_count end)
    for i = 1, math.min(10, #files_list) do
        table.insert(stats.most_downloaded, files_list[i])
    end

    -- Count active uploads / 统计活跃上传
    for _, session in pairs(upload_sessions) do
        if session.status == UploadStatus.UPLOADING or session.status == UploadStatus.PENDING then
            if not account_id or session.account_id == account_id then
                stats.active_uploads = stats.active_uploads + 1
            end
        end
    end

    return stats
end
-- ============================================================================
-- Module Registration / 模块注册
-- ============================================================================
--[[
    Get module info
    获取模块信息
    @return table module information
]]
function _M.get_info()
    local total_files = 0

    for _ in pairs(file_metadata) do
        total_files = total_files + 1
    end

    -- Get memory info / 获取内存信息
    local mem_available, mem_total = get_available_memory()

    return {
        name = "Large Attachment Module",
        name_zh = "超大附件模块",
        version = _M._VERSION,
        author = _M._AUTHOR,
        enabled = config.enabled,
        max_file_size = config.max_file_size,
        chunk_size = config.chunk_size,
        storage_provider = config.storage_provider,
        memory = {
            available = mem_available,
            total = mem_total,
            recommended_chunk_size = _M.get_recommended_chunk_size()
        },
        new_functions = {
            "check_available_memory - Memory availability check / 内存可用性检查",
            "perform_memory_cleanup - Memory cleanup / 内存清理",
            "get_recommended_chunk_size - Recommended chunk size / 推荐分块大小"
        }
    }
end
return _M
