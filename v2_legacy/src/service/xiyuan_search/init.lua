---
--- 搜索服务
--- 汐源邮箱业务逻辑层 - 搜索服务入口
---

local xiyuan_search_engine = require("service.xiyuan_search.engine")
local xiyuan_search_query = require("service.xiyuan_search.query")
local xiyuan_search_filter = require("service.xiyuan_search.filter")
local xiyuan_search_escape = require("service.xiyuan_search.escape")

local _M = {
    version = "2.0.0",

    -- 引擎
    Engine = xiyuan_search_engine.Engine,

    -- 查询构建器
    Query = xiyuan_search_query,

    -- 过滤器
    Filter = xiyuan_search_filter,

    -- 转义工具
    Escape = xiyuan_search_escape,
}

--- 创建搜索引擎
function _M.create_engine(config)
    return xiyuan_search_engine.Engine.new(config)
end

--- 快速搜索
function _M.quick_search(query, options)
    local engine = xiyuan_search_engine.Engine.new(options)
    return engine:search(query)
end

--- 高级搜索
function _M.advanced_search(criteria, options)
    local query = xiyuan_search_query.build(criteria)
    local engine = xiyuan_search_engine.Engine.new(options)
    return engine:search(query)
end

return _M
