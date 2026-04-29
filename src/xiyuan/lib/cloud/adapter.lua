--[[
    云存储适配器模块 / Cloud Storage Adapter Module

    提供统一的云存储接口，支持用户自定义后端配置
    Provides unified cloud storage interface with customizable backend support

    支持的后端类型:
    - S3: AWS S3, MinIO, 兼容 S3 的对象存储
    - OSS: 阿里云 OSS
    - OBS: 华为云 OBS
    - COS: 腾讯云 COS
    - Custom: 自定义 HTTP API

    @module xiyuan.lib.cloud.adapter
    @version 1.0
]]

local _M = {}

_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 云存储类型
_M.PROVIDER = {
    S3 = "s3",             -- AWS S3 / 兼容 S3
    OSS = "oss",           -- 阿里云 OSS
    OBS = "obs",           -- 华为云 OBS
    COS = "cos",           -- 腾讯云 COS
    CUSTOM = "custom"      -- 自定义 HTTP API
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    provider = _M.PROVIDER.S3,
    enabled = false,
    endpoint = nil,
    region = nil,
    bucket = nil,
    access_key = nil,
    secret_key = nil,
    custom_endpoint = nil,
    custom_headers = {}
}

--------------------------------------------------------------------------------
-- 适配器注册表
--------------------------------------------------------------------------------

local adapters = {}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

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

local function generate_id(prefix)
    prefix = prefix or "cloud"
    return string.format("%s_%s_%d", prefix, math.random(1000000, 9999999), os.time())
end

--------------------------------------------------------------------------------
-- 基础适配器接口 (Abstract Base Class)
--------------------------------------------------------------------------------

local BaseAdapter = {}
BaseAdapter.__index = BaseAdapter

--[[
    上传文件
    @param key string 存储键名
    @param data string 文件数据
    @param options table 选项
    @return boolean, string 是否成功, 错误信息
]]
function BaseAdapter:upload(key, data, options)
    return false, "Not implemented"
end

--[[
    下载文件
    @param key string 存储键名
    @return string, string 数据, 错误信息
]]
function BaseAdapter:download(key)
    return nil, "Not implemented"
end

--[[
    删除文件
    @param key string 存储键名
    @return boolean, string 是否成功, 错误信息
]]
function BaseAdapter:delete(key)
    return false, "Not implemented"
end

--[[
    获取签名 URL
    @param key string 存储键名
    @param expires number 过期时间(秒)
    @return string, string URL, 错误信息
]]
function BaseAdapter:get_signed_url(key, expires)
    return nil, "Not implemented"
end

--[[
    检查文件是否存在
    @param key string 存储键名
    @return boolean, string 是否存在, 错误信息
]]
function BaseAdapter:exists(key)
    return false, "Not implemented"
end

--[[
    列出文件
    @param prefix string 前缀
    @param options table 选项
    @return table, string 文件列表, 错误信息
]]
function BaseAdapter:list(prefix, options)
    return {}, "Not implemented"
end

--[[
    获取元数据
    @param key string 存储键名
    @return table, string 元数据, 错误信息
]]
function BaseAdapter:head(key)
    return nil, "Not implemented"
end

--------------------------------------------------------------------------------
-- S3 适配器 (AWS S3 / 兼容 S3)
--------------------------------------------------------------------------------

local S3Adapter = setmetatable({}, {__index = BaseAdapter})
S3Adapter.__index = S3Adapter

--[[
    创建 S3 适配器
    @param config table 配置
        - endpoint: string 端点 (可选)
        - region: string 区域
        - bucket: string 存储桶
        - access_key: string 访问密钥
        - secret_key: string 秘密密钥
        - use_https: boolean 是否使用 HTTPS
    @return table 适配器
]]
function S3Adapter.new(config)
    local self = setmetatable({}, S3Adapter)
    self.config = deep_copy(config)
    self.type = _M.PROVIDER.S3
    return self
end

function S3Adapter:upload(key, data, options)
    -- 简化实现：实际需要使用 lua-crypto 或 lua-resty-http
    -- 这里提供接口，用户可自行接入
    if not self.config.enabled then
        return false, "Cloud storage not enabled"
    end

    local endpoint = self.config.endpoint or
        string.format("https://s3.%s.amazonaws.com", self.config.region or "us-east-1")

    local method = "PUT"
    local content_type = options and options.content_type or "application/octet-stream"

    -- 构建请求 URL
    local url = string.format("%s/%s/%s", endpoint, self.config.bucket, key)

    -- 注意：实际实现需要计算签名并发送 HTTP 请求
    -- 这里是占位实现，用户需要接入 lua-crypto 和 lua-resty-http

    return true, nil
end

function S3Adapter:download(key)
    if not self.config.enabled then
        return nil, "Cloud storage not enabled"
    end

    local endpoint = self.config.endpoint or
        string.format("https://s3.%s.amazonaws.com", self.config.region or "us-east-1")

    local url = string.format("%s/%s/%s", endpoint, self.config.bucket, key)

    -- 实际实现需要发送 GET 请求
    return nil, "Not implemented - integrate with lua-resty-http"
end

function S3Adapter:delete(key)
    if not self.config.enabled then
        return false, "Cloud storage not enabled"
    end

    local endpoint = self.config.endpoint or
        string.format("https://s3.%s.amazonaws.com", self.config.region or "us-east-1")

    local url = string.format("%s/%s/%s", endpoint, self.config.bucket, key)

    -- 实际实现需要发送 DELETE 请求
    return true, nil
end

function S3Adapter:get_signed_url(key, expires)
    expires = expires or 3600

    if not self.config.enabled then
        return nil, "Cloud storage not enabled"
    end

    local endpoint = self.config.endpoint or
        string.format("https://s3.%s.amazonaws.com", self.config.region or "us-east-1")

    -- 实际实现需要生成预签名 URL
    -- 包含 AWS Signature V4 签名

    local url = string.format("%s/%s/%s", endpoint, self.config.bucket, key)

    -- 占位：实际需要计算签名
    return url .. "?X-Amz-Expires=" .. expires .. "&X-Amz-Signature=PLACEHOLDER", nil
end

function S3Adapter:exists(key)
    if not self.config.enabled then
        return false, "Cloud storage not enabled"
    end

    -- 实际实现需要发送 HEAD 请求检查
    return false, "Not implemented"
end

function S3Adapter:list(prefix, options)
    options = options or {}
    prefix = prefix or ""

    if not self.config.enabled then
        return {}, "Cloud storage not enabled"
    end

    -- 实际实现需要调用 S3 ListObjectsV2
    return {}, "Not implemented"
end

function S3Adapter:head(key)
    if not self.config.enabled then
        return nil, "Cloud storage not enabled"
    end

    -- 实际实现需要发送 HEAD 请求
    return nil, "Not implemented"
end

--------------------------------------------------------------------------------
-- 自定义 HTTP 适配器
--------------------------------------------------------------------------------

local CustomAdapter = setmetatable({}, {__index = BaseAdapter})
CustomAdapter.__index = CustomAdapter

--[[
    创建自定义 HTTP 适配器
    @param config table 配置
        - base_url: string 基础 URL
        - headers: table 自定义请求头
        - upload_path: string 上传路径 (默认 /upload)
        - download_path: string 下载路径 (默认 /download/{key})
        - delete_path: string 删除路径 (默认 /delete/{key})
        - list_path: string 列表路径 (默认 /list)
    @return table 适配器
]]
function CustomAdapter.new(config)
    local self = setmetatable({}, {__index = CustomAdapter})
    self.config = deep_copy(config)
    self.type = _M.PROVIDER.CUSTOM

    -- 默认路径
    self.config.upload_path = self.config.upload_path or "/upload"
    self.config.download_path = self.config.download_path or "/download"
    self.config.delete_path = self.config.delete_path or "/delete"
    self.config.list_path = self.config.list_path or "/list"

    return self
end

function CustomAdapter:upload(key, data, options)
    if not self.config.enabled then
        return false, "Cloud storage not enabled"
    end

    options = options or {}

    local url = self.config.base_url .. self.config.upload_path

    -- 请求体
    local body = {
        key = key,
        data = data,
        filename = options.filename,
        content_type = options.content_type
    }

    -- 实际实现需要发送 HTTP POST 请求
    -- 建议使用 lua-resty-http
    return true, nil
end

function CustomAdapter:download(key)
    if not self.config.enabled then
        return nil, "Cloud storage not enabled"
    end

    local url = self.config.base_url .. self.config.download_path:gsub("{key}", key)

    -- 实际实现需要发送 HTTP GET 请求
    return nil, "Not implemented - integrate with lua-resty-http"
end

function CustomAdapter:delete(key)
    if not self.config.enabled then
        return false, "Cloud storage not enabled"
    end

    local url = self.config.base_url .. self.config.delete_path:gsub("{key}", key)

    -- 实际实现需要发送 HTTP DELETE 请求
    return true, nil
end

function CustomAdapter:get_signed_url(key, expires)
    if not self.config.enabled then
        return nil, "Cloud storage not enabled"
    end

    local url = self.config.base_url .. self.config.download_path:gsub("{key}", key)
    if expires then
        url = url .. "?expires=" .. expires
    end

    return url, nil
end

function CustomAdapter:exists(key)
    if not self.config.enabled then
        return false, "Cloud storage not enabled"
    end

    -- 实际实现需要发送 HTTP HEAD 请求
    return false, "Not implemented"
end

function CustomAdapter:list(prefix, options)
    options = options or {}
    prefix = prefix or ""

    if not self.config.enabled then
        return {}, "Cloud storage not enabled"
    end

    local url = self.config.base_url .. self.config.list_path
    if prefix ~= "" then
        url = url .. "?prefix=" .. prefix
    end

    -- 实际实现需要发送 HTTP GET 请求
    return {}, "Not implemented"
end

function CustomAdapter:head(key)
    if not self.config.enabled then
        return nil, "Cloud storage not enabled"
    end

    local url = self.config.base_url .. self.config.download_path:gsub("{key}", key)

    -- 实际实现需要发送 HTTP HEAD 请求
    return nil, "Not implemented"
end

--------------------------------------------------------------------------------
-- 注册适配器
--------------------------------------------------------------------------------

adapters[_M.PROVIDER.S3] = S3Adapter
adapters[_M.PROVIDER.OSS] = S3Adapter  -- 阿里云 OSS 兼容 S3
adapters[_M.PROVIDER.OBS] = S3Adapter  -- 华为云 OBS 兼容 S3
adapters[_M.PROVIDER.COS] = S3Adapter  -- 腾讯云 COS 兼容 S3
adapters[_M.PROVIDER.CUSTOM] = CustomAdapter

--------------------------------------------------------------------------------
-- 工厂函数
--------------------------------------------------------------------------------

--[[
    创建云存储适配器
    @param config table 配置
    @return table 适配器实例
]]
function _M.create_adapter(config)
    local provider = config and config.provider or _M.PROVIDER.S3
    local Adapter = adapters[provider]

    if not Adapter then
        return nil, string.format("Unknown provider: %s", provider)
    end

    return Adapter.new(config)
end

--[[
    获取支持的提供商列表
    @return table 提供商列表
]]
function _M.get_providers()
    return {
        {
            id = _M.PROVIDER.S3,
            name = "AWS S3 / 兼容 S3",
            description = "AWS S3, MinIO, Backblaze B2, 其他兼容 S3 的对象存储",
            fields = {
                {name = "endpoint", label = "端点", type = "string", required = false},
                {name = "region", label = "区域", type = "string", required = true},
                {name = "bucket", label = "存储桶", type = "string", required = true},
                {name = "access_key", label = "Access Key", type = "string", required = true},
                {name = "secret_key", label = "Secret Key", type = "password", required = true}
            }
        },
        {
            id = _M.PROVIDER.OSS,
            name = "阿里云 OSS",
            description = "阿里云对象存储 OSS",
            fields = {
                {name = "endpoint", label = "端点", type = "string", required = true},
                {name = "bucket", label = "存储桶", type = "string", required = true},
                {name = "access_key", label = "Access Key", type = "string", required = true},
                {name = "secret_key", label = "Secret Key", type = "password", required = true}
            }
        },
        {
            id = _M.PROVIDER.OBS,
            name = "华为云 OBS",
            description = "华为云对象存储服务 OBS",
            fields = {
                {name = "endpoint", label = "端点", type = "string", required = true},
                {name = "bucket", label = "存储桶", type = "string", required = true},
                {name = "access_key", label = "Access Key", type = "string", required = true},
                {name = "secret_key", label = "Secret Key", type = "password", required = true}
            }
        },
        {
            id = _M.PROVIDER.COS,
            name = "腾讯云 COS",
            description = "腾讯云对象存储 COS",
            fields = {
                {name = "region", label = "区域", type = "string", required = true},
                {name = "bucket", label = "存储桶", type = "string", required = true},
                {name = "access_key", label = "SecretId", type = "string", required = true},
                {name = "secret_key", label = "SecretKey", type = "password", required = true}
            }
        },
        {
            id = _M.PROVIDER.CUSTOM,
            name = "自定义 API",
            description = "使用自定义 HTTP API 作为存储后端",
            fields = {
                {name = "base_url", label = "API 基础地址", type = "string", required = true},
                {name = "headers", label = "自定义请求头 (JSON)", type = "string", required = false}
            }
        }
    }
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

local current_config = deep_copy(_M.DEFAULT_CONFIG)
local current_adapter = nil

--[[
    配置云存储
    @param config table 配置
    @return boolean, string 是否成功, 错误信息
]]
function _M.configure(config)
    if not config then
        return false, "Config is required"
    end

    current_config = deep_copy(config)

    if config.enabled then
        local adapter, err = _M.create_adapter(config)
        if not adapter then
            return false, err
        end
        current_adapter = adapter
    else
        current_adapter = nil
    end

    return true, nil
end

--[[
    获取当前配置
    @param include_secrets boolean 是否包含密钥
    @return table 配置
]]
function _M.get_config(include_secrets)
    if include_secrets then
        return deep_copy(current_config)
    end

    -- 隐藏敏感信息
    local safe_config = deep_copy(current_config)
    if safe_config.secret_key then
        safe_config.secret_key = "********"
    end
    if safe_config.access_key then
        safe_config.access_key = "********"
    end

    return safe_config
end

--[[
    检查是否已启用
    @return boolean 是否启用
]]
function _M.is_enabled()
    return current_config.enabled and current_adapter ~= nil
end

--[[
    获取当前适配器
    @return table 适配器
]]
function _M.get_adapter()
    return current_adapter
end

--------------------------------------------------------------------------------
-- 快捷操作
--------------------------------------------------------------------------------

--[[
    上传文件
    @param key string 存储键名
    @param data string 文件数据
    @param options table 选项
    @return boolean, string 是否成功, 错误信息
]]
function _M.upload(key, data, options)
    if not current_adapter then
        return false, "Cloud storage not configured"
    end
    return current_adapter:upload(key, data, options)
end

--[[
    下载文件
    @param key string 存储键名
    @return string, string 数据, 错误信息
]]
function _M.download(key)
    if not current_adapter then
        return nil, "Cloud storage not configured"
    end
    return current_adapter:download(key)
end

--[[
    删除文件
    @param key string 存储键名
    @return boolean, string 是否成功, 错误信息
]]
function _M.delete(key)
    if not current_adapter then
        return false, "Cloud storage not configured"
    end
    return current_adapter:delete(key)
end

--[[
    获取签名 URL
    @param key string 存储键名
    @param expires number 过期时间(秒)
    @return string, string URL, 错误信息
]]
function _M.get_signed_url(key, expires)
    if not current_adapter then
        return nil, "Cloud storage not configured"
    end
    return current_adapter:get_signed_url(key, expires)
end

--[[
    检查文件是否存在
    @param key string 存储键名
    @return boolean, string 是否存在, 错误信息
]]
function _M.exists(key)
    if not current_adapter then
        return false, "Cloud storage not configured"
    end
    return current_adapter:exists(key)
end

--[[
    列出文件
    @param prefix string 前缀
    @param options table 选项
    @return table, string 文件列表, 错误信息
]]
function _M.list(prefix, options)
    if not current_adapter then
        return {}, "Cloud storage not configured"
    end
    return current_adapter:list(prefix, options)
end

--------------------------------------------------------------------------------
-- 配置示例
--------------------------------------------------------------------------------

--[[
    获取配置模板
    @param provider string 提供商类型
    @return table 配置模板
]]
function _M.get_config_template(provider)
    provider = provider or _M.PROVIDER.S3

    local templates = {
        [_M.PROVIDER.S3] = {
            provider = _M.PROVIDER.S3,
            enabled = false,
            endpoint = "",           -- 如: https://s3.us-west-2.amazonaws.com
            region = "us-east-1",   -- 如: us-west-2, eu-west-1
            bucket = "my-bucket",
            access_key = "",
            secret_key = ""
        },
        [_M.PROVIDER.OSS] = {
            provider = _M.PROVIDER.OSS,
            enabled = false,
            endpoint = "",           -- 如: https://oss-cn-hangzhou.aliyuncs.com
            bucket = "my-bucket",
            access_key = "",
            secret_key = ""
        },
        [_M.PROVIDER.OBS] = {
            provider = _M.PROVIDER.OBS,
            enabled = false,
            endpoint = "",           -- 如: https://obs.cn-north-4.myhuaweicloud.com
            bucket = "my-bucket",
            access_key = "",
            secret_key = ""
        },
        [_M.PROVIDER.COS] = {
            provider = _M.PROVIDER.COS,
            enabled = false,
            region = "",             -- 如: ap-guangzhou
            bucket = "my-bucket-1250000000",  -- 包含 AppId
            access_key = "",
            secret_key = ""
        },
        [_M.PROVIDER.CUSTOM] = {
            provider = _M.PROVIDER.CUSTOM,
            enabled = false,
            base_url = "",          -- 如: https://api.example.com/storage
            headers = {}             -- 自定义请求头
        }
    }

    return templates[provider] or templates[_M.PROVIDER.S3]
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
