--[[
    Large Attachment Module - Upload Management
    超大附件模块 - 上传管理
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
local file_metadata = const.file_metadata
local UploadStatus = const.UploadStatus
-- ============================================================================
-- Utility Functions (local) / 工具函数（本地）
-- ============================================================================



local function calculate_checksum(data)
    local sum = 0
    for i = 1, #data do
        sum = (sum + data:byte(i)) % 2147483647
    end
    return string.format("%08x", sum)
end

local function get_file_extension(filename)
    if type(filename) ~= "string" then
        return ""
    end
    return filename:match("%.([^%.]+)$") or ""
end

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
-- Export / 导出
-- ============================================================================
return _M
