--[[
    Large Attachment Upload - Upload Related Functions
    超大附件上传模块 - 上传相关功能
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    This module provides upload functionality for large attachments.
    本模块提供大附件的上传功能。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.large_attachment.large_attachment_constants")
local utils = require("xiyuan.core.large_attachment.large_attachment_utils")
pcall(require, "xiyuan.core.logger")
-- ============================================================================
-- Local Aliases / 本地别名
-- ============================================================================
local UploadStatus = constants.UploadStatus
local config = constants.config
local upload_sessions = constants.upload_sessions
local file_metadata = constants.file_metadata
local error_codes = constants._M
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0"
}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Storage handler / 存储处理器
local storage_handler = nil
-- ============================================================================
-- Internal Functions / 内部函数
-- ============================================================================
--[[
    Initialize storage handler
    初始化存储处理器
    @param storage_type string storage type
    @param storage_config table storage configuration
    @return boolean, string success, error
]]
local function init_storage(storage_type)
    storage_type = storage_type or config.storage_provider or constants.StorageProvider.LOCAL

    if storage_type == constants.StorageProvider.LOCAL then
        -- Create local storage handler / 创建本地存储处理器
        storage_handler = {
            init = function(path)
                path = path or config.storage_path
                local ok = os.execute("mkdir -p " .. path)
                return ok ~= nil
            end,
            write_chunk = function(sid, chunk_index, data)
                local dir = config.storage_path .. "/" .. sid
                os.execute("mkdir -p " .. dir)
                local f, err = io.open(dir .. "/chunk_" .. chunk_index, "wb")
                if not f then
                    return false, err
                end
                f:write(data)
                f:close()
                return true
            end,
            read_chunk = function(sid, chunk_index)
                local path = config.storage_path .. "/" .. sid .. "/chunk_" .. chunk_index
                local f, err = io.open(path, "rb")
                if not f then
                    return nil, err
                end
                local data = f:read("*a")
                f:close()
                return data
            end,
            delete_chunk = function(sid, chunk_index)
                local path = config.storage_path .. "/" .. sid .. "/chunk_" .. chunk_index
                return os.remove(path) ~= nil
            end,
            combine_chunks = function(sid, output_path)
                local dir = config.storage_path .. "/" .. sid
                local outf, err = io.open(output_path, "wb")
                if not outf then
                    return false, err
                end
                local i = 0
                while true do
                    local chunk_path = dir .. "/chunk_" .. i
                    local f = io.open(chunk_path, "rb")
                    if not f then
                        break
                    end
                    outf:write(f:read("*a"))
                    f:close()
                    os.remove(chunk_path)
                    i = i + 1
                end
                outf:close()
                os.execute("rmdir " .. dir)
                return true
            end,
            delete_object = function(path)
                return os.remove(path) ~= nil
            end
        }
    else
        -- Placeholder for other storage providers / 其他存储提供商的占位符
        storage_handler = {
            init = function()
                return true
            end,
            write_chunk = function()
                return false, "Storage not implemented"
            end,
            read_chunk = function()
                return nil, "Storage not implemented"
            end,
            delete_chunk = function()
                return false, "Storage not implemented"
            end,
            combine_chunks = function()
                return false, "Storage not implemented"
            end,
            delete_object = function()
                return false, "Storage not implemented"
            end
        }
    end

    -- Initialize storage / 初始化存储
    if storage_handler then
        local ok, err = storage_handler:init()
        if not ok then
            return false, "Failed to initialize storage: " .. (err or "unknown error")
        end
    end

    return true
end
-- ============================================================================
-- Public Functions / 公共函数
-- ============================================================================
--[[
    Initialize large attachment module
    初始化大附件模块
    @param options table configuration options
    @return boolean, string success, error
]]
function _M.init(options)
    options = options or {}

    -- Merge configuration / 合并配置
    for key, value in pairs(constants.default_config) do
        if options[key] ~= nil then
            config[key] = options[key]
        else
            config[key] = value
        end
    end

    -- Initialize storage / 初始化存储
    local ok, err = init_storage(config.storage_provider, config.cloud_config)
    if not ok then
        return false, err
    end

    return true
end
--[[
    Initialize an upload session
    初始化上传会话
    @param account_id string account ID
    @param filename string filename
    @param file_size number file size in bytes
    @param options table additional options
    @return string, table, string session_id, session_info, error
]]
function _M.init_upload(account_id, filename, file_size, options)
    options = options or {}

    -- Validate filename / 验证文件名
    local ok, err = utils.validate_filename(filename)
    if not ok then
        return nil, nil, error_codes.new("ATT_001", err, {filename = filename})
    end

    -- Check file size / 检查文件大小
    if file_size > config.max_file_size then
        return nil, nil, error_codes.new("ATT_002",
            string.format("File size exceeds maximum: %d > %d", file_size, config.max_file_size),
            {file_size = file_size, max_size = config.max_file_size})
    end

    -- Check memory / 检查内存
    local mem_required = utils.estimate_memory_usage(file_size, config.chunk_size)
    local mem_ok, mem_err = utils.check_memory(mem_required)
    if not mem_ok then
        return nil, nil, error_codes.new("ATT_003", mem_err, {required = mem_required})
    end

    -- Generate session ID / 生成会话ID
    local session_id = utils.generate_session_id("upld")

    -- Calculate chunks / 计算分块数
    local total_chunks = math.ceil(file_size / config.chunk_size)

    -- Create session / 创建会话
    local session = {
        session_id = session_id,
        account_id = account_id,
        filename = filename,
        file_size = file_size,
        mime_type = options.mime_type or "application/octet-stream",
        chunk_size = config.chunk_size,
        total_chunks = total_chunks,
        uploaded_chunks = 0,
        uploaded_bytes = 0,
        status = UploadStatus.PENDING,
        checksum = options.checksum or "",
        created_at = os.time(),
        expires_at = os.time() + config.session_timeout,
        metadata = options.metadata or {},
        chunks = {}
    }

    -- Store session / 存储会话
    upload_sessions[session_id] = session

    return session_id, session, nil
end
--[[
    Upload a chunk
    上传分块
    @param session_id string session ID
    @param chunk_index number chunk index (0-based)
    @param data string chunk data
    @param checksum string optional chunk checksum
    @return boolean, string, table success, error, chunk_info
]]
function _M.upload_chunk(session_id, chunk_index, data, checksum)
    -- Validate session / 验证会话
    local session = upload_sessions[session_id]
    if not session then
        return false, error_codes.new("ATT_004", "Session not found", {session_id = session_id})
    end

    -- Check session status / 检查会话状态
    if session.status ~= UploadStatus.PENDING and session.status ~= UploadStatus.UPLOADING then
        return false, error_codes.new("ATT_005",
            string.format("Invalid session status: %s", session.status),
            {session_id = session_id, status = session.status})
    end

    -- Validate chunk index / 验证分块索引
    if chunk_index < 0 or chunk_index >= session.total_chunks then
        return false, error_codes.new("ATT_006",
            string.format("Invalid chunk index: %d (total: %d)", chunk_index, session.total_chunks),
            {chunk_index = chunk_index, total_chunks = session.total_chunks})
    end

    -- Check if chunk already uploaded / 检查分块是否已上传
    if session.chunks[chunk_index] then
        return true, nil, {chunk_index = chunk_index, already_uploaded = true}
    end

    -- Write chunk to storage / 写入分块到存储
    if storage_handler then
        local ok, err = storage_handler:write_chunk(session_id, chunk_index, data)
        if not ok then
            local err_msg = "Failed to write chunk: " .. (err or "unknown")
            return false, error_codes.new("ATT_007", err_msg, {
                session_id = session_id,
                chunk_index = chunk_index
            })
        end
    end

    -- Calculate checksum if not provided / 如果未提供则计算校验和
    if not checksum and data then
        checksum = utils.calculate_checksum(data, "md5")
    end

    -- Store chunk info / 存储分块信息
    session.chunks[chunk_index] = {
        index = chunk_index,
        size = #data,
        checksum = checksum,
        uploaded_at = os.time()
    }

    -- Update session / 更新会话
    session.uploaded_chunks = session.uploaded_chunks + 1
    session.uploaded_bytes = session.uploaded_bytes + #data
    session.status = UploadStatus.UPLOADING

    return true, nil, {
        chunk_index = chunk_index,
        uploaded_chunks = session.uploaded_chunks,
        total_chunks = session.total_chunks,
        uploaded_bytes = session.uploaded_bytes,
        file_size = session.file_size
    }
end
--[[
    Get upload progress
    获取上传进度
    @param session_id string session ID
    @return table, string progress info, error
]]
function _M.get_progress(session_id)
    local session = upload_sessions[session_id]
    if not session then
        return nil, error_codes.new("ATT_004", "Session not found", {session_id = session_id})
    end

    local progress = {
        session_id = session.session_id,
        filename = session.filename,
        file_size = session.file_size,
        uploaded_bytes = session.uploaded_bytes,
        uploaded_chunks = session.uploaded_chunks,
        total_chunks = session.total_chunks,
        status = session.status,
        progress_percent = session.file_size > 0
            and math.floor((session.uploaded_bytes / session.file_size) * 100)
            or 0,
        remaining_bytes = session.file_size - session.uploaded_bytes,
        remaining_chunks = session.total_chunks - session.uploaded_chunks,
        created_at = session.created_at,
        expires_at = session.expires_at
    }

    return progress
end
--[[
    Complete upload
    完成上传
    @param session_id string session ID
    @return string, table, string file_id, file_info, error
]]
function _M.complete_upload(session_id)
    -- Validate session / 验证会话
    local session = upload_sessions[session_id]
    if not session then
        return nil, nil, error_codes.new("ATT_004", "Session not found", {session_id = session_id})
    end

    -- Check if all chunks uploaded / 检查是否所有分块已上传
    if session.uploaded_chunks < session.total_chunks then
        return nil, nil, error_codes.new("ATT_008",
            string.format("Upload incomplete: %d/%d chunks", session.uploaded_chunks, session.total_chunks),
            {session_id = session_id, uploaded = session.uploaded_chunks, total = session.total_chunks})
    end

    -- Combine chunks / 合并分块
    local file_id = utils.generate_file_id()
    local storage_path = config.storage_path .. "/" .. file_id .. "_" .. session.filename

    if storage_handler then
        local ok, err = storage_handler:combine_chunks(session_id, storage_path)
        if not ok then
            return nil, nil, error_codes.new("ATT_009", "Failed to combine chunks: " .. (err or "unknown"))
        end
    end

    -- Create file metadata / 创建文件元数据
    local file = {
        file_id = file_id,
        account_id = session.account_id,
        filename = session.filename,
        size = session.file_size,
        mime_type = session.mime_type,
        storage_path = storage_path,
        checksum = session.checksum,
        created_at = os.time(),
        updated_at = os.time(),
        download_count = 0,
        upload_session_id = session_id,
        metadata = session.metadata
    }

    -- Store metadata / 存储元数据
    file_metadata[file_id] = file

    -- Update session / 更新会话
    session.status = UploadStatus.COMPLETED
    session.file_id = file_id

    -- Clean up / 清理
    upload_sessions[session_id] = nil

    return file_id, file, nil
end
--[[
    Cancel upload
    取消上传
    @param session_id string session ID
    @return boolean, string success, error
]]
function _M.cancel_upload(session_id)
    local session = upload_sessions[session_id]
    if not session then
        return false, error_codes.new("ATT_004", "Session not found", {session_id = session_id})
    end

    -- Clean up chunks / 清理分块
    if storage_handler then
        for i = 0, session.total_chunks - 1 do
            storage_handler:delete_chunk(session_id, i)
        end
    end

    -- Update session / 更新会话
    session.status = UploadStatus.CANCELLED

    -- Remove session / 移除会话
    upload_sessions[session_id] = nil

    return true
end
--[[
    Pause upload
    暂停上传
    @param session_id string session ID
    @return boolean, string success, error
]]
function _M.pause_upload(session_id)
    local session = upload_sessions[session_id]
    if not session then
        return false, error_codes.new("ATT_004", "Session not found", {session_id = session_id})
    end

    if session.status ~= UploadStatus.UPLOADING and session.status ~= UploadStatus.PENDING then
        return false, error_codes.new("ATT_005",
            string.format("Cannot pause session with status: %s", session.status))
    end

    session.status = UploadStatus.PAUSED
    return true
end
--[[
    Resume upload
    恢复上传
    @param session_id string session ID
    @return boolean, string success, error
]]
function _M.resume_upload(session_id)
    local session = upload_sessions[session_id]
    if not session then
        return false, error_codes.new("ATT_004", "Session not found", {session_id = session_id})
    end

    if session.status ~= UploadStatus.PAUSED then
        return false, error_codes.new("ATT_005",
            string.format("Cannot resume session with status: %s", session.status))
    end

    -- Check expiration / 检查过期
    if os.time() > session.expires_at then
        _M.cancel_upload(session_id)
        return false, error_codes.new("ATT_010", "Session expired")
    end

    session.status = UploadStatus.UPLOADING
    return true
end
--[[
    Clean up expired sessions
    清理过期的会话
    @return number sessions cleaned
]]
function _M.cleanup_expired_sessions()
    local now = os.time()
    local cleaned = 0

    for session_id, session in pairs(upload_sessions) do
        if session.expires_at < now then
            _M.cancel_upload(session_id)
            cleaned = cleaned + 1
        end
    end

    return cleaned
end
-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
