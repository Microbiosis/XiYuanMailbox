--[[
    超大附件中转站模块 / Large Attachment Transfer Station Module

    支持超大附件云端中转，自动适配服务器限制
    Support large file cloud transfer with automatic server limit adaptation

    @module xiyuan.lib.transfer
    @version 1.0
]]

local _M = {}

_M._VERSION = "1.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 中转状态
_M.STATUS = {
    UPLOADING = "uploading",
    UPLOADED = "uploaded",
    DOWNLOADING = "downloading",
    DOWNLOADED = "downloaded",
    EXPIRED = "expired",
    DELETED = "deleted"
}

-- 存储类型
_M.STORAGE_TYPE = {
    CLOUD = "cloud",
    SELF_HOSTED = "self_hosted",
    CDN = "cdn"
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    max_file_size = 2 * 1024 * 1024 * 1024,  -- 2GB
    default_expiry = 7 * 24 * 3600,          -- 7天
    max_expiry = 30 * 24 * 3600,             -- 30天
    auto_adapt = true,                        -- 自动适配
    compression = true,
    encrypt_upload = false,
    chunk_size = 10 * 1024 * 1024             -- 10MB chunks
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 文件记录
local files = {}

-- 下载链接
local download_links = {}

-- 配置
local config = deep_copy(_M.DEFAULT_CONFIG)

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id(prefix)
    prefix = prefix or "trf"
    return string.format("%s_%s_%d", prefix, math.random(1000000, 9999999), os.time())
end

local function generate_token()
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local result = {}
    for i = 1, 32 do
        result[i] = string.sub(chars, math.random(1, #chars), math.random(1, #chars))
    end
    return table.concat(result)
end

local function format_size(bytes)
    if bytes < 1024 then
        return bytes .. " B"
    elseif bytes < 1024 * 1024 then
        return string.format("%.1f KB", bytes / 1024)
    elseif bytes < 1024 * 1024 * 1024 then
        return string.format("%.1f MB", bytes / 1024 / 1024)
    else
        return string.format("%.2f GB", bytes / 1024 / 1024 / 1024)
    end
end

local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

--------------------------------------------------------------------------------
-- 文件管理
--------------------------------------------------------------------------------

--[[
    上传文件到中转站
    @param file_info table 文件信息
        - name: string 文件名
        - size: number 文件大小
        - type: string MIME类型
        - data: string 文件数据(可选)
    @param options table 上传选项
        - expiry_days: number 过期天数
        - password: string 下载密码
        - max_downloads: number 最大下载次数
    @return string, nil 文件ID或错误
]]
function _M.upload(file_info, options)
    options = options or {}

    if not file_info or not file_info.name then
        return nil, "File name required"
    end

    local file_id = generate_id("file")

    -- 计算过期时间
    local expiry_days = options.expiry_days or math.floor(config.default_expiry / 86400)
    local expires_at = os.time() + (expiry_days * 86400)

    local file = {
        id = file_id,
        name = file_info.name,
        size = file_info.size or 0,
        type = file_info.type or "application/octet-stream",
        status = _M.STATUS.UPLOADING,
        storage_type = config.storage_type or _M.STORAGE_TYPE.CLOUD,
        expires_at = expires_at,
        created_at = os.time(),
        uploaded_at = nil,
        downloads = 0,
        max_downloads = options.max_downloads,
        password = options.password,
        checksum = nil,
        url = nil,
        metadata = file_info.metadata or {}
    }

    files[file_id] = file

    -- 模拟上传完成
    file.status = _M.STATUS.UPLOADED
    file.uploaded_at = os.time()
    file.url = string.format("https://transfer.example.com/f/%s", file_id)
    file.checksum = string.format("%08x", os.time())

    return file_id
end

--[[
    获取文件信息
    @param file_id string 文件ID
    @return table 文件信息
]]
function _M.get_file(file_id)
    return files[file_id]
end

--[[
    删除文件
    @param file_id string 文件ID
    @return boolean 是否成功
]]
function _M.delete_file(file_id)
    local file = files[file_id]
    if not file then
        return false
    end

    file.status = _M.STATUS.DELETED
    return true
end

--[[
    获取文件列表
    @param options table 查询选项
    @return table 文件列表
]]
function _M.list_files(options)
    options = options or {}
    local result = {}

    for _, file in pairs(files) do
        if file.status ~= _M.STATUS.DELETED then
            local include = true

            -- 检查过期
            if file.expires_at and os.time() > file.expires_at then
                file.status = _M.STATUS.EXPIRED
                include = false
            end

            if include then
                table.insert(result, deep_copy(file))
            end
        end
    end

    -- 排序
    table.sort(result, function(a, b)
        return (a.created_at or 0) > (b.created_at or 0)
    end)

    return result
end

--------------------------------------------------------------------------------
-- 下载链接管理
--------------------------------------------------------------------------------

--[[
    生成分享链接
    @param file_id string 文件ID
    @param options table 链接选项
        - expiry_hours: number 链接有效期(小时)
        - password: string 下载密码
        - max_downloads: number 最大下载次数
    @return string, nil 下载链接或错误
]]
function _M.create_download_link(file_id, options)
    options = options or {}
    local file = files[file_id]

    if not file then
        return nil, "File not found"
    end

    if file.status ~= _M.STATUS.UPLOADED then
        return nil, "File not ready"
    end

    local link_id = generate_id("link")
    local token = generate_token()

    -- 计算过期时间
    local expiry_hours = options.expiry_hours or 24
    local expires_at = os.time() + (expiry_hours * 3600)

    local link = {
        id = link_id,
        token = token,
        file_id = file_id,
        url = string.format("https://transfer.example.com/d/%s", token),
        status = "active",
        expires_at = expires_at,
        max_downloads = options.max_downloads,
        current_downloads = 0,
        password_required = options.password ~= nil,
        password = options.password,
        created_at = os.time()
    }

    download_links[link_id] = link

    -- 更新文件下载链接
    file.url = link.url

    return link_id, link.url
end

--[[
    使用链接下载文件
    @param token string 下载令牌
    @param password string 下载密码(如果有)
    @return table, nil 下载信息或错误
]]
function _M.download_with_link(token, password)
    local link_id, link

    for id, l in pairs(download_links) do
        if l.token == token then
            link_id = id
            link = l
            break
        end
    end

    if not link then
        return nil, "Invalid download link"
    end

    if link.status ~= "active" then
        return nil, "Link expired or disabled"
    end

    -- 检查过期
    if os.time() > link.expires_at then
        link.status = "expired"
        return nil, "Link expired"
    end

    -- 检查下载次数
    if link.max_downloads and link.current_downloads >= link.max_downloads then
        return nil, "Download limit reached"
    end

    -- 检查密码
    if link.password_required then
        if password ~= link.password then
            return nil, "Invalid password"
        end
    end

    -- 更新下载次数
    link.current_downloads = link.current_downloads + 1

    local file = files[link.file_id]
    if file then
        file.downloads = (file.downloads or 0) + 1
    end

    return {
        file_id = link.file_id,
        file_name = file and file.name or "unknown",
        file_size = file and file.size or 0,
        url = file and file.url
    }
end

--------------------------------------------------------------------------------
-- 服务器限制适配
--------------------------------------------------------------------------------

--[[
    检测服务器附件限制
    @return table 限制信息
]]
function _M.detect_server_limits()
    -- 模拟检测结果
    return {
        max_single_file = 25 * 1024 * 1024,  -- 25MB
        max_total_attachments = 100 * 1024 * 1024,  -- 100MB
        supported_types = {"image/*", "application/pdf", "application/zip"},
        requires_bulk = true
    }
end

--[[
    检查文件是否需要中转
    @param file_size number 文件大小
    @return boolean 是否需要中转
]]
function _M.requires_transfer(file_size)
    local limits = _M.detect_server_limits()
    return file_size > limits.max_single_file
end

--[[
    自动决定上传方式
    @param file_info table 文件信息
    @return string 上传方式 ("inline" | "transfer")
]]
function _M.decide_upload_method(file_info)
    if _M.requires_transfer(file_info.size or 0) then
        return "transfer"
    end
    return "inline"
end

--------------------------------------------------------------------------------
-- 批量管理
--------------------------------------------------------------------------------

--[[
    批量上传
    @param file_list table 文件列表
    @param options table 上传选项
    @return table 上传结果
]]
function _M.batch_upload(file_list, options)
    local results = {}
    local success = 0
    local failed = 0

    for _, file_info in ipairs(file_list or {}) do
        local file_id, err = _M.upload(file_info, options)
        if file_id then
            success = success + 1
            table.insert(results, {
                file_id = file_id,
                name = file_info.name,
                status = "success",
                url = files[file_id] and files[file_id].url
            })
        else
            failed = failed + 1
            table.insert(results, {
                name = file_info.name,
                status = "failed",
                error = err
            })
        end
    end

    return {
        total = #file_list,
        success = success,
        failed = failed,
        results = results
    }
end

--------------------------------------------------------------------------------
-- 过期管理
--------------------------------------------------------------------------------

--[[
    清理过期文件
    @return number 清理数量
]]
function _M.cleanup_expired()
    local count = 0
    local now = os.time()

    for id, file in pairs(files) do
        if file.expires_at and now > file.expires_at then
            file.status = _M.STATUS.EXPIRED
            count = count + 1
        end
    end

    return count
end

--[[
    延长文件有效期
    @param file_id string 文件ID
    @param days number 延长的天数
    @return boolean 是否成功
]]
function _M.extend_expiry(file_id, days)
    local file = files[file_id]
    if not file then
        return false
    end

    local additional = (days or 7) * 86400
    local new_expiry = (file.expires_at or os.time()) + additional

    -- 检查是否超过最大限制
    local max_expiry = os.time() + config.max_expiry
    if new_expiry > max_expiry then
        new_expiry = max_expiry
    end

    file.expires_at = new_expiry
    return true
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置中转站配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.max_file_size then
        config.max_file_size = cfg.max_file_size
    end
    if cfg.default_expiry then
        config.default_expiry = cfg.default_expiry
    end
    if cfg.chunk_size then
        config.chunk_size = cfg.chunk_size
    end
end

--[[
    获取中转站配置
    @return table 配置
]]
function _M.get_config()
    return deep_copy(config)
end

--------------------------------------------------------------------------------
-- 统计信息
--------------------------------------------------------------------------------

--[[
    获取统计信息
    @return table 统计
]]
function _M.get_stats()
    local total_files = 0
    local total_size = 0
    local total_downloads = 0
    local expired = 0

    for _, file in pairs(files) do
        if file.status ~= _M.STATUS.DELETED then
            total_files = total_files + 1
            total_size = total_size + (file.size or 0)
            total_downloads = total_downloads + (file.downloads or 0)

            if file.status == _M.STATUS.EXPIRED then
                expired = expired + 1
            end
        end
    end

    return {
        total_files = total_files,
        total_size = total_size,
        formatted_size = format_size(total_size),
        total_downloads = total_downloads,
        expired_files = expired,
        active_links = #download_links
    }
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
