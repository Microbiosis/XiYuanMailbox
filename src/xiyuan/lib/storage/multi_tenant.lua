--[[
    Multi-tenant Support Module
    多租户支持模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides domain-level isolation, user permission management, resource quota control
    提供域名级别隔离、用户权限管理、资源配额控制

    Author: Microbiosis (明微)
]]
local _M = {}
-- ============================================================================
-- Dependencies / 依赖项
-- ============================================================================
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
-- ============================================================================
-- 性能优化：缓存全局函数
-- ============================================================================
local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local os_time = os.time
local math_floor = math.floor
local table_concat = table.concat
local table_insert = table.insert
local string_format = string.format
-- ============================================================================
-- External Libraries / 外部库
-- ============================================================================
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
-- LuaFileSystem module / LuaFileSystem 模块
-- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
local lfs_ok, lfs = pcall(require, "_lfs")
if not lfs_ok then
    lfs_ok, lfs = pcall(require, "lfs")
end
if not lfs_ok then
    lfs = nil
end
-- LuaFileSystem: MIT License - File system operations
-- LuaFileSystem: MIT 许可证 - 文件系统操作
-- ============================================================================
-- Constants / 常量定义 (Lua 5.5 const 语义)
-- ============================================================================
local DATA_DIR = "./data"
local TENANTS_FILE = DATA_DIR .. "/tenants.json"
local DEFAULT_TENANT_CONFIG = {
    max_users = 100,
    max_storage = 10 * 1024 * 1024 * 1024,  -- 10GB
    features = {"imap", "smtp", "calendar", "contacts"},
}
local DEFAULT_USER_QUOTA = 1024 * 1024 * 1024  -- 1GB
-- 权限层级定义
_M.RoleHierarchy = {
    SUPER_ADMIN = 100,
    OWNER = 80,
    ADMIN = 60,
    MEMBER = 40,
}
-- 权限定义
_M.Permissions = {
    super_admin = {"*"},
    owner = {
        "manage_tenant", "manage_users", "delete_tenant",
        "view_stats", "manage_quota", "use_mail",
        "use_calendar", "use_contacts",
    },
    admin = {
        "manage_users", "view_stats", "use_mail",
        "use_calendar", "use_contacts",
    },
    member = {
        "use_mail", "use_calendar", "use_contacts",
    },
}
-- 租户状态
_M.TenantStatus = {
    ACTIVE = "active",
    SUSPENDED = "suspended",
    DELETED = "deleted",
}
-- ============================================================================
-- 工具函数
-- ============================================================================
--- 生成唯一ID
local function generate_id(prefix)
    prefix = prefix or "id"
    local timestamp = math_floor(os_time() * 1000)
    local random = math_floor(math.random() * 10000)
    return string_format("%s_%d_%04d", prefix, timestamp, random)
end
--- 验证域名格式
local function validate_domain(domain)
    if not domain or type(domain) ~= "string" then
        return false, "域名不能为空"
    end
    local pattern = "^%w[-%w]*%.[a-zA-Z][a-zA-Z]*$"
    if not string.match(domain, pattern) then
        return false, "域名格式不正确"
    end
    return true
end
--- 验证邮箱格式
local function validate_email(email)
    if not email or type(email) ~= "string" then
        return false, "邮箱不能为空"
    end
    local local_part, domain = string.match(email, "^(.+)@(.+)$")
    if not local_part or not domain then
        return false, "邮箱格式不正确"
    end
    local valid_domain = validate_domain(domain)
    if not valid_domain then
        return false, "邮箱域名无效"
    end
    return true
end
--- 格式化字节大小
local function format_size(bytes)
    if not bytes or bytes < 0 then
        return "0 B"
    end
    local units = {"B", "KB", "MB", "GB", "TB"}
    local i = 1
    while bytes >= 1024 and i < #units do
        bytes = bytes / 1024
        i = i + 1
    end
    return string_format("%.2f %s", bytes, units[i])
end
--- 深度拷贝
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
-- ============================================================================
-- 数据存储
-- ============================================================================
local StorageManager = {}
--- 确保数据目录存在
function StorageManager.ensure_data_dir()
    local attr = lfs and lfs.attributes(DATA_DIR)
    if not attr or attr.mode ~= "directory" then
        -- Use platform.mkdir for cross-platform directory creation
        -- 使用 platform.mkdir 进行跨平台目录创建
        platform.mkdir(DATA_DIR)
    end
    return true
end
--- 加载租户数据
function StorageManager:load()
    local ok = self:ensure_data_dir()
    if not ok then
        return nil, "无法创建数据目录"
    end

    local file = io.open(TENANTS_FILE, "r")
    if not file then
        return {
            tenants = {},
            users = {},
            _meta = {
                version = "1.0",
                created_at = os_time(),
                updated_at = os_time(),
            }
        }
    end

    local content = file:read("*all")
    file:close()

    if not content or content == "" then
        return {
            tenants = {},
            users = {},
            _meta = { version = "1.0", created_at = os_time(), updated_at = os_time() }
        }
    end

    -- 简单的 JSON 解析
    local success, data = pcall(function()
        -- 使用 dkjson 如果可用
        local dkjson_loaded, dkjson = pcall(require, "dkjson")
        if dkjson_loaded and dkjson then
            local obj, _, err = dkjson.decode(content, 1, nil)
            if err then error("JSON parse error: " .. tostring(err)) end
            return obj
        else
            -- 使用安全的 JSON 解码替代 loadstring
            -- Use safe JSON decoding instead of loadstring
            local result, parse_err = common.safe_json_decode(content)
            if not result then
                error("JSON parse error: " .. tostring(parse_err))
            end
            return result
        end
    end)

    if not success then
        return nil, "数据加载失败: " .. tostring(data)
    end

    return data
end
--- 保存租户数据
function StorageManager:save(data)
    local ok = self:ensure_data_dir()
    if not ok then
        return false, "无法创建数据目录"
    end

    data._meta = data._meta or {}
    data._meta.updated_at = os_time()

    local file = io.open(TENANTS_FILE, "w")
    if not file then
        return false, "无法打开文件"
    end

    -- JSON 编码
    local success, content = pcall(function()
        local dkjson_loaded, dkjson = pcall(require, "dkjson")
        if dkjson_loaded and dkjson then
            return dkjson.encode(data, { indent = true })
        else
            -- 简单的 tostring 序列化
            return _M._serialize(data)
        end
    end)

    if not success then
        file:close()
        return false, "序列化失败"
    end

    file:write(content)
    file:close()
    return true
end
-- ============================================================================
-- 简单的 JSON 序列化
-- ============================================================================
function _M._serialize(obj, indent)
    indent = indent or 0
    local indent_str = string.rep("    ", indent)
    local next_indent = string.rep("    ", indent + 1)

    if obj == nil then
        return "null"
    elseif type(obj) == "boolean" then
        return obj and "true" or "false"
    elseif type(obj) == "number" then
        return tostring(obj)
    elseif type(obj) == "string" then
        local escaped = obj
            :gsub("\\", "\\\\")
            :gsub('"', '\\"')
            :gsub("\n", "\\n")
            :gsub("\r", "\\r")
            :gsub("\t", "\\t")
        return '"' .. escaped .. '"'
    elseif type(obj) == "table" then
        local is_array = #obj > 0
        if is_array then
            local items = {}
            for i, v in ipairs(obj) do
                items[i] = _M._serialize(v, indent + 1)
            end
            return "[\n" .. next_indent .. table_concat(items, ",\n" .. next_indent) .. "\n" .. indent_str .. "]"
        else
            local items = {}
            for k, v in pairs(obj) do
                if type(k) == "string" then
                    table_insert(items, string_format('"%s": %s', k, _M._serialize(v, indent + 1)))
                end
            end
            return "{\n" .. next_indent .. table_concat(items, ",\n" .. next_indent) .. "\n" .. indent_str .. "}"
        end
    else
        return "null"
    end
end
-- ============================================================================
-- 多租户管理器
-- ============================================================================
local MultiTenant = {}
MultiTenant.__index = MultiTenant
--- 创建多租户管理器实例
function _M.new(config)
    local instance = {
        storage = StorageManager,
        data = nil,
        config = config or {},
    }
    setmetatable(instance, MultiTenant)
    instance:init()
    return instance
end
--- 初始化
function MultiTenant:init()
    self.data = self.storage:load()
    if not self.data then
        self.data = {
            tenants = {},
            users = {},
            _meta = { version = "1.0", created_at = os_time(), updated_at = os_time() }
        }
    end
end
-- ============================================================================
-- 租户管理
-- ============================================================================
--- 创建租户
function MultiTenant:create_tenant(data)
    if not data.domain then
        return nil, "域名不能为空"
    end

    local valid, err = validate_domain(data.domain)
    if not valid then
        return nil, err
    end

    -- 检查域名是否已存在
    if self.data.tenants[data.domain] then
        return nil, "域名已存在"
    end

    local tenant = {
        id = generate_id("tenant"),
        domain = data.domain,
        name = data.name or data.domain,
        status = _M.TenantStatus.ACTIVE,
        config = deep_copy(DEFAULT_TENANT_CONFIG),
        max_users = data.max_users or DEFAULT_TENANT_CONFIG.max_users,
        max_storage = data.max_storage or DEFAULT_TENANT_CONFIG.max_storage,
        features = data.features or DEFAULT_TENANT_CONFIG.features,
        created_at = os_time(),
        updated_at = os_time(),
    }

    -- 合并自定义配置
    if data.config then
        for k, v in pairs(data.config) do
            tenant.config[k] = v
        end
    end

    self.data.tenants[data.domain] = tenant
    self.storage:save(self.data)

    return tenant
end
--- 获取租户
function MultiTenant:get_tenant(domain)
    return self.data.tenants[domain]
end
--- 获取租户列表
function MultiTenant:get_all_tenants()
    local result = {}
    for _, tenant in pairs(self.data.tenants) do
        table_insert(result, tenant)
    end
    return result
end
--- 更新租户
function MultiTenant:update_tenant(domain, updates)
    local tenant = self.data.tenants[domain]
    if not tenant then
        return false, "租户不存在"
    end

    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "domain" then
            tenant[k] = v
        end
    end
    tenant.updated_at = os_time()

    self.storage:save(self.data)
    return true
end
--- 删除租户
function MultiTenant:delete_tenant(domain)
    if not self.data.tenants[domain] then
        return false, "租户不存在"
    end

    -- 标记为已删除而不是直接删除
    self.data.tenants[domain].status = _M.TenantStatus.DELETED
    self.data.tenants[domain].deleted_at = os_time()

    self.storage:save(self.data)
    return true
end
--- 暂停租户
function MultiTenant:suspend_tenant(domain)
    local tenant = self.data.tenants[domain]
    if not tenant then
        return false, "租户不存在"
    end

    tenant.status = _M.TenantStatus.SUSPENDED
    tenant.suspended_at = os_time()

    self.storage:save(self.data)
    return true
end
--- 恢复租户
function MultiTenant:resume_tenant(domain)
    local tenant = self.data.tenants[domain]
    if not tenant then
        return false, "租户不存在"
    end

    tenant.status = _M.TenantStatus.ACTIVE
    tenant.resumed_at = os_time()

    self.storage:save(self.data)
    return true
end
-- ============================================================================
-- 用户管理
-- ============================================================================
--- 创建用户
function MultiTenant:create_user(tenant_domain, user_data)
    local tenant = self.data.tenants[tenant_domain]
    if not tenant then
        return nil, "租户不存在"
    end

    if not user_data.email then
        return nil, "邮箱不能为空"
    end

    local valid, err = validate_email(user_data.email)
    if not valid then
        return nil, err
    end

    -- 检查邮箱是否已存在
    if self.data.users[user_data.email] then
        return nil, "用户已存在"
    end

    -- 检查租户用户数限制
    local tenant_user_count = 0
    for _, user in pairs(self.data.users) do
        if user.tenant_domain == tenant_domain then
            tenant_user_count = tenant_user_count + 1
        end
    end

    if tenant_user_count >= tenant.max_users then
        return nil, "租户用户数已达上限"
    end

    local user = {
        id = generate_id("user"),
        email = user_data.email,
        username = user_data.username or user_data.email:match("^([^@]+)"),
        password_hash = user_data.password_hash or "",
        role = user_data.role or "member",
        tenant_domain = tenant_domain,
        quota = user_data.quota or DEFAULT_USER_QUOTA,
        used_storage = 0,
        status = "active",
        created_at = os_time(),
        updated_at = os_time(),
    }

    self.data.users[user_data.email] = user
    self.storage:save(self.data)

    return user
end
--- 获取用户
function MultiTenant:get_user(email)
    return self.data.users[email]
end
--- 获取租户用户列表
function MultiTenant:get_tenant_users(tenant_domain)
    local result = {}
    for _, user in pairs(self.data.users) do
        if user.tenant_domain == tenant_domain then
            table_insert(result, user)
        end
    end
    return result
end
--- 更新用户
function MultiTenant:update_user(email, updates)
    local user = self.data.users[email]
    if not user then
        return false, "用户不存在"
    end

    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "email" and k ~= "tenant_domain" then
            user[k] = v
        end
    end
    user.updated_at = os_time()

    self.storage:save(self.data)
    return true
end
--- 删除用户
function MultiTenant:delete_user(email)
    if not self.data.users[email] then
        return false, "用户不存在"
    end

    self.data.users[email] = nil
    self.storage:save(self.data)
    return true
end
-- ============================================================================
-- 权限检查
-- ============================================================================
--- 检查权限
function MultiTenant:has_permission(user, permission)
    if not user then
        return false
    end

    local tenant = self.data.tenants[user.tenant_domain]
    if not tenant or tenant.status ~= _M.TenantStatus.ACTIVE then
        return false
    end

    local permissions = _M.Permissions[user.role]
    if not permissions then
        return false
    end

    if permissions[1] == "*" then
        return true
    end

    for _, p in ipairs(permissions) do
        if p == permission then
            return true
        end
    end

    return false
end
--- 检查功能是否启用
function MultiTenant:is_feature_enabled(tenant_domain, feature)
    local tenant = self.data.tenants[tenant_domain]
    if not tenant then
        return false
    end

    for _, f in ipairs(tenant.features or {}) do
        if f == feature then
            return true
        end
    end

    return false
end
--- 检查配额
function MultiTenant:check_quota(tenant_id, _resource)
    local user = self.data.users[tenant_id]
    if not user then
        return false, "用户不存在"
    end

    if user.used_storage >= user.quota then
        return false, "存储配额已用完"
    end

    return true, {
        used = user.used_storage,
        quota = user.quota,
        available = user.quota - user.used_storage,
        percent = (user.used_storage / user.quota) * 100,
    }
end
--- 更新存储使用量
function MultiTenant:update_storage_usage(email, delta)
    local user = self.data.users[email]
    if not user then
        return false, "用户不存在"
    end

    user.used_storage = user.used_storage + delta
    if user.used_storage < 0 then
        user.used_storage = 0
    end
    user.updated_at = os_time()

    self.storage:save(self.data)
    return true
end
-- ============================================================================
-- 统计信息
-- ============================================================================
--- 获取租户统计
function MultiTenant:get_tenant_stats(domain)
    local tenant = self.data.tenants[domain]
    if not tenant then
        return nil
    end

    local user_count = 0
    local total_storage = 0

    for _, user in pairs(self.data.users) do
        if user.tenant_domain == domain then
            user_count = user_count + 1
            total_storage = total_storage + user.used_storage
        end
    end

    return {
        tenant = tenant,
        user_count = user_count,
        total_storage = total_storage,
        storage_used_percent = (total_storage / tenant.max_storage) * 100,
        users = tenant.max_users,
        user_usage_percent = (user_count / tenant.max_users) * 100,
    }
end
--- 获取全局统计
function MultiTenant:get_global_stats()
    local tenant_count = 0
    local user_count = 0
    local total_storage = 0

    for _, tenant in pairs(self.data.tenants) do
        if tenant.status ~= _M.TenantStatus.DELETED then
            tenant_count = tenant_count + 1
        end
    end

    for _, user in pairs(self.data.users) do
        user_count = user_count + 1
        total_storage = total_storage + user.used_storage
    end

    return {
        tenant_count = tenant_count,
        user_count = user_count,
        total_storage = total_storage,
        storage_formatted = format_size(total_storage),
    }
end
return _M
