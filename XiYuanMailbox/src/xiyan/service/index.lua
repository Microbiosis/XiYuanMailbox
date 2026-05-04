--[[
XiYuan Service Layer - 服务层模块索引

汐源邮箱 - 潮汐之源，连接无限

导出所有服务层模块。
]]

------------------------------------------------------------------------------
-- 延迟加载服务层模块
------------------------------------------------------------------------------

local _service_modules = {
    Account = "xiyan.service.XiYuanAccount",
    Mail = "xiyan.service.XiYuanMail",
    Sync = "xiyan.service.XiYuanSync",
    Search = "xiyan.service.XiYuanSearch",
    Filter = "xiyan.service.XiYuanFilter",
    Thread = "xiyan.service.XiYuanThread",
    Contact = "xiyan.service.XiYuanContact",
    BatchOp = "xiyan.service.XiYuanBatchOp",
    Scheduler = "xiyan.service.XiYuanScheduler",
    Queue = "xiyan.service.XiYuanQueue",
    NetClient = "xiyan.service.XiYuanNetClient",
}

local _cache = {}

--- 加载模块 @en Load
-- @function load @en Load
-- @tparam string name 模块名 @en Load
-- @treturn any 模块 @en Load
local function load(name)
    if _cache[name] then
        return _cache[name]
    end

    local module_name = _service_modules[name]
    if not module_name then
        return nil, "module not found: " .. name
    end

    local ok, module = pcall(require, module_name)
    if not ok then
        return nil, module
    end

    _cache[name] = module
    return module
end

--- 批量加载
-- @function require_all
-- @return table 所有模块
local function require_all()
    local result = {}
    for name in pairs(_service_modules) do
        result[name] = load(name)
    end
    return result
end

--- 获取所有模块名
-- @function list
-- @return table 模块名列表
local function list()
    local result = {}
    for name in pairs(_service_modules) do
        table.insert(result, name)
    end
    return result
end

------------------------------------------------------------------------------
-- 服务层接口
------------------------------------------------------------------------------

return {
    -- 模块加载
    load = load,
    require_all = require_all,
    list = list,

    -- 服务模块
    Account = setmetatable({}, {
        __call = function()
            return load("Account")
        end,
    }),
    Mail = setmetatable({}, {
        __call = function()
            return load("Mail")
        end,
    }),
    Sync = setmetatable({}, {
        __call = function()
            return load("Sync")
        end,
    }),
    Search = setmetatable({}, {
        __call = function()
            return load("Search")
        end,
    }),
    Filter = setmetatable({}, {
        __call = function()
            return load("Filter")
        end,
    }),
    Thread = setmetatable({}, {
        __call = function()
            return load("Thread")
        end,
    }),
    Contact = setmetatable({}, {
        __call = function()
            return load("Contact")
        end,
    }),
    BatchOp = setmetatable({}, {
        __call = function()
            return load("BatchOp")
        end,
    }),
    Scheduler = setmetatable({}, {
        __call = function()
            return load("Scheduler")
        end,
    }),
    Queue = setmetatable({}, {
        __call = function()
            return load("Queue")
        end,
    }),
    NetClient = setmetatable({}, {
        __call = function()
            return load("NetClient")
        end,
    }),
}
