--[[
    Large Attachment Download - Download Link and File Management
    超大附件下载模块 - 下载链接和文件管理功能
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    This module provides download link and file management functionality.
    本模块提供下载链接和文件管理功能。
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
local LinkType = constants.LinkType
local config = constants.config
local file_metadata = constants.file_metadata
local download_links = constants.download_links
local error_codes = constants._M
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0"
}
-- ============================================================================
-- Storage Handler Reference / 存储处理器引用
-- ============================================================================
local storage_handler = nil
--[[
    Set storage handler
    设置存储处理器
    @param handler table storage handler
]]
function _M.set_storage_handler(handler)
    storage_handler = handler
end
-- ============================================================================
-- Download Link Functions / 下载链接功能
-- ============================================================================
--[[
    Create download link
    创建下载链接
    @param file_id string file ID
    @param options table link options
    @return string, table link_id, error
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
    local link_id = utils.generate_link_id()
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
-- File Management Functions / 文件管理功能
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
    local count = 0

    for _, file in pairs(file_metadata) do
        if not account_id or file.account_id == account_id then
            -- Apply filters / 应用过滤器
            local match = true

            if filters.mime_type and file.mime_type ~= filters.mime_type then
                match = false
            end

            if filters.min_size and file.size < filters.min_size then
                match = false
            end

            if filters.max_size and file.size > filters.max_size then
                match = false
            end

            if filters.filename_pattern and not file.filename:match(filters.filename_pattern) then
                match = false
            end

            if match then
                count = count + 1
                if count > offset and #results < limit then
                    table.insert(results, file)
                end
            end
        end
    end

    return results, count
end
--[[
    Delete file
    删除文件
    @param file_id string file ID
    @return boolean, string success, error
]]
function _M.delete_file(file_id)
    local file = file_metadata[file_id]
    if not file then
        return false, error_codes.new("ATT_005", "File not found", {file_id = file_id})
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

    return true
end
-- ============================================================================
-- Cleanup Functions / 清理功能
-- ============================================================================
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
-- Statistics Functions / 统计功能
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
    for _, session in pairs(constants.upload_sessions) do
        if session.status == constants.UploadStatus.UPLOADING or session.status == constants.UploadStatus.PENDING then
            if not account_id or session.account_id == account_id then
                stats.active_uploads = stats.active_uploads + 1
            end
        end
    end

    return stats
end
-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
