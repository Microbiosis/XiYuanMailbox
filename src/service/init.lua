---
--- 汐源邮箱 v2.0 业务逻辑层入口
---

local _M = {}

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Service Layer"
_M._DESCRIPTION = "汐源邮箱业务逻辑层"

-- ============================================
-- 核心服务
-- ============================================

_M.account = require("service.xiyuan_account")
_M.mailbox = require("service.xiyuan_mailbox")
_M.contact = require("service.xiyuan_contact")
_M.sync = require("service.xiyuan_sync")
_M.search = require("service.xiyuan_search")
_M.security = require("service.xiyuan_security")

-- ============================================
-- 服务管理器
-- ============================================

local ServiceManager = {}
local _instance = nil

--- 获取服务管理器实例
function _M.get_manager()
    if not _instance then
        _instance = ServiceManager
        _instance:_init()
    end
    return _instance
end

function ServiceManager:_init()
    self._services = {}
    self._initialized = false
end

--- 初始化服务
function _M.initialize()
    local manager = _M.get_manager()
    if manager._initialized then
        return
    end

    -- 初始化各个服务
    local xiyuan_log = require("xiyuan.xiyuan_log")
    local log = xiyuan_log.get_logger("service")

    log:info("初始化业务逻辑层...")

    -- 初始化账户服务
    self._services.account = _M.account

    -- 初始化邮箱服务
    self._services.mailbox = _M.mailbox

    -- 初始化联系人服务
    self._services.contact = _M.contact

    -- 初始化同步服务
    self._services.sync = _M.sync

    -- 初始化搜索服务
    self._services.search = _M.search

    -- 初始化安全服务
    self._services.security = _M.security

    manager._initialized = true
    log:info("业务逻辑层初始化完成")
end

--- 获取服务
function _M.get_service(name)
    local manager = _M.get_manager()
    return manager._services[name]
end

--- 创建服务实例
function _M.create_service(name, ...)
    local service = _M.get_service(name)
    if service and service.create then
        return service.create(...)
    end
    return nil
end

-- ============================================
-- 便捷访问
-- ============================================

--- 获取账户服务
function _M.get_account_service()
    return _M.get_service("account")
end

--- 获取邮箱服务
function _M.get_mailbox_service()
    return _M.get_service("mailbox")
end

--- 获取联系人服务
function _M.get_contact_service()
    return _M.get_service("contact")
end

--- 获取同步服务
function _M.get_sync_service()
    return _M.get_service("sync")
end

--- 获取搜索服务
function _M.get_search_service(account_id)
    return _M.search.create_service(account_id)
end

--- 获取安全服务
function _M.get_security_service()
    return _M.get_service("security")
end

return _M
