--[[
    云存储模块 / Cloud Storage Module

    统一云存储接口，支持用户自定义后端配置
    Unified cloud storage interface with customizable backend support

    @module xiyuan.lib.cloud
    @version 1.0
]]

local _M = {}

_M._VERSION = "v1.0.0"

-- 导入适配器 (使用相对路径)
local adapter = require("xiyuan.lib.cloud.cloud_adapter")
_M.adapter = adapter

-- 导出常量
_M.PROVIDER = _M.adapter.PROVIDER

-- 导出工厂函数
_M.create_adapter = _M.adapter.create_adapter
_M.get_providers = _M.adapter.get_providers
_M.get_config_template = _M.adapter.get_config_template

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    配置云存储
    @param config table 配置
    @return boolean, string 是否成功, 错误信息
]]
function _M.configure(config)
    return _M.adapter.configure(config)
end

--[[
    获取当前配置
    @param include_secrets boolean 是否包含密钥
    @return table 配置
]]
function _M.get_config(include_secrets)
    return _M.adapter.get_config(include_secrets)
end

--[[
    检查是否已启用
    @return boolean 是否启用
]]
function _M.is_enabled()
    return _M.adapter.is_enabled()
end

--[[
    获取当前适配器
    @return table 适配器
]]
function _M.get_adapter()
    return _M.adapter.get_adapter()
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
    return _M.adapter.upload(key, data, options)
end

--[[
    下载文件
    @param key string 存储键名
    @return string, string 数据, 错误信息
]]
function _M.download(key)
    return _M.adapter.download(key)
end

--[[
    删除文件
    @param key string 存储键名
    @return boolean, string 是否成功, 错误信息
]]
function _M.delete(key)
    return _M.adapter.delete(key)
end

--[[
    获取签名 URL
    @param key string 存储键名
    @param expires number 过期时间(秒)
    @return string, string URL, 错误信息
]]
function _M.get_signed_url(key, expires)
    return _M.adapter.get_signed_url(key, expires)
end

--[[
    检查文件是否存在
    @param key string 存储键名
    @return boolean, string 是否存在, 错误信息
]]
function _M.exists(key)
    return _M.adapter.exists(key)
end

--[[
    列出文件
    @param prefix string 前缀
    @param options table 选项
    @return table, string 文件列表, 错误信息
]]
function _M.list(prefix, options)
    return _M.adapter.list(prefix, options)
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
