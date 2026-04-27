--[[
    Large Attachment Module - Download & File Management
    超大附件模块 - 下载与文件管理
    Part of large_attachment.lua split
    Author: Microbiosis
]]
-- ============================================================================
-- Requires / 依赖
-- ============================================================================
local const = require("xiyuan.core.large_attachment_constants")
local _M = const._M
local config = const.config
local file_metadata = const.file_metadata
local download_links = const.download_links
local upload_sessions = const.upload_sessions
local LinkType = const.LinkType
local UploadStatus = const.UploadStatus
local error_codes = const.error_codes
local logger = const.logger
-- ============================================================================
-- Utility Functions (local) / 工具函数（本地）
-- ============================================================================
local function generate_link_id()
    local random = {}
    for _ = 1, 16 do
        table.insert(random, string.format("%02x", math.random(0, 255)))
    end
    return table.concat(random, "")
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
    local mem_ok, mem_utils = pcall(require, "xiyuan.core.large_attachment_utils")
    local mem_available, mem_total = 0, 0
    if mem_ok and mem_utils and mem_utils.get_available_memory then
        mem_available, mem_total = mem_utils.get_available_memory()
    end

    local recommended_chunk = config.chunk_size
    if mem_ok and mem_utils and mem_utils._M and mem_utils._M.get_recommended_chunk_size then
        recommended_chunk = mem_utils._M.get_recommended_chunk_size()
    end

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
            recommended_chunk_size = recommended_chunk
        },
        new_functions = {
            "check_available_memory - Memory availability check / 内存可用性检查",
            "perform_memory_cleanup - Memory cleanup / 内存清理",
            "get_recommended_chunk_size - Recommended chunk size / 推荐分块大小"
        }
    }
end
-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
