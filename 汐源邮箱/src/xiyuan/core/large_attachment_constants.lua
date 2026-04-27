--[[
    Large Attachment Module - Constants & Configuration
    超大附件模块 - 常量与配置
    Part of large_attachment.lua split
    Author: Microbiosis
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
-- Expose to parent module / 暴露给父模块
-- ============================================================================
return {
    _M = _M,
    config = config,
    default_config = default_config,
    upload_sessions = upload_sessions,
    file_metadata = file_metadata,
    download_links = download_links,
    UploadStatus = UploadStatus,
    StorageProvider = StorageProvider,
    LinkType = LinkType,
    error_codes = error_codes,
    logger = logger
}
