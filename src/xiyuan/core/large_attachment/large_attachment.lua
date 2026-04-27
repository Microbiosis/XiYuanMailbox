--[[
    Large Attachment Module - Unified Entry Point
    超大附件模块 - 统一入口
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    This is the unified entry point for the large attachment module.
    The module is split into the following submodules:
    - large_attachment_constants: Constants, enums and configuration
    - large_attachment_utils: Utility functions
    - large_attachment_upload: Upload related functionality
    - large_attachment_download: Download link and file management

    本模块是大附件处理的统一入口。
    模块拆分为以下子模块：
    - large_attachment_constants: 常量、枚举和配置
    - large_attachment_utils: 工具函数
    - large_attachment_upload: 上传相关功能
    - large_attachment_download: 下载链接和文件管理
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local constants = require("xiyuan.core.large_attachment.large_attachment_constants")
local utils = require("xiyuan.core.large_attachment.large_attachment_utils")
local upload = require("xiyuan.core.large_attachment.large_attachment_upload")
local download = require("xiyuan.core.large_attachment.large_attachment_download")
pcall(require, "xiyuan.core.logger")
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export submodules / 导出子模块
    constants = constants,
    utils = utils,
    -- Export enums / 导出枚举
    UploadStatus = constants.UploadStatus,
    StorageProvider = constants.StorageProvider,
    LinkType = constants.LinkType
}
-- ============================================================================
-- Expose Storage Handler / 暴露存储处理器
-- ============================================================================
-- Set storage handler for download module / 为下载模块设置存储处理器
download.set_storage_handler(nil)
-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
--[[
    Initialize large attachment module
    初始化大附件模块
    @param options table configuration options
    @return boolean, string success, error
]]
function _M.init(options)
    return upload.init(options)
end
-- ============================================================================
-- Upload Functions / 上传功能
-- ============================================================================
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
    return upload.init_upload(account_id, filename, file_size, options)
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
    return upload.upload_chunk(session_id, chunk_index, data, checksum)
end
--[[
    Get upload progress
    获取上传进度
    @param session_id string session ID
    @return table, string progress info, error
]]
function _M.get_progress(session_id)
    return upload.get_progress(session_id)
end
--[[
    Complete upload
    完成上传
    @param session_id string session ID
    @return string, table, string file_id, file_info, error
]]
function _M.complete_upload(session_id)
    return upload.complete_upload(session_id)
end
--[[
    Cancel upload
    取消上传
    @param session_id string session ID
    @return boolean, string success, error
]]
function _M.cancel_upload(session_id)
    return upload.cancel_upload(session_id)
end
--[[
    Pause upload
    暂停上传
    @param session_id string session ID
    @return boolean, string success, error
]]
function _M.pause_upload(session_id)
    return upload.pause_upload(session_id)
end
--[[
    Resume upload
    恢复上传
    @param session_id string session ID
    @return boolean, string success, error
]]
function _M.resume_upload(session_id)
    return upload.resume_upload(session_id)
end
--[[
    Clean up expired sessions
    清理过期的会话
    @return number sessions cleaned
]]
function _M.cleanup_expired_sessions()
    return upload.cleanup_expired_sessions()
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
    return download.create_download_link(file_id, options)
end
--[[
    Get download link info
    获取下载链接信息
    @param link_id string link ID
    @return table, nil link info or nil
]]
function _M.get_link_info(link_id)
    return download.get_link_info(link_id)
end
--[[
    Validate download link
    验证下载链接
    @param link_id string link ID
    @param options table validation options
    @return boolean, string, table success, error, file data
]]
function _M.validate_link(link_id, options)
    return download.validate_link(link_id, options)
end
--[[
    Record download
    记录下载
    @param link_id string link ID
    @return boolean success
]]
function _M.record_download(link_id)
    return download.record_download(link_id)
end
--[[
    Delete download link
    删除下载链接
    @param link_id string link ID
    @return boolean success
]]
function _M.delete_link(link_id)
    return download.delete_link(link_id)
end
--[[
    List download links for file
    列出文件的下载链接
    @param file_id string file ID
    @return table list of links
]]
function _M.list_links(file_id)
    return download.list_links(file_id)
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
    return download.get_file(file_id)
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
    return download.list_files(account_id, filters, pagination)
end
--[[
    Delete file
    删除文件
    @param file_id string file ID
    @return boolean, string success, error
]]
function _M.delete_file(file_id)
    return download.delete_file(file_id)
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
    return download.cleanup_expired_links()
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
    return download.get_statistics(account_id)
end
-- ============================================================================
-- Module Info / 模块信息
-- ============================================================================
--[[
    Get module info
    获取模块信息
    @return table module information
]]
function _M.get_info()
    -- Get memory info / 获取内存信息
    local mem_available, mem_total = utils.get_available_memory()

    return {
        name = "Large Attachment Module",
        version = _M._VERSION,
        author = _M._AUTHOR,
        features = {
            chunked_upload = true,
            resumable_upload = true,
            download_links = true,
            storage_providers = {
                local_storage = true,
                s3 = false,
                oss = false,
                gcs = false,
                azure = false
            }
        },
        config = constants.config,
        memory = {
            available = mem_available,
            total = mem_total,
            available_formatted = string.format("%.2f MB", mem_available / (1024 * 1024)),
            total_formatted = string.format("%.2f MB", mem_total / (1024 * 1024))
        }
    }
end
-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
