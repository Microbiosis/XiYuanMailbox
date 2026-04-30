---
--- 汐源邮箱搜索服务 - 主模块
---

local xiyuan_search_service = {}
local _M = xiyuan_search_service

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Search Service"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_index = require("storage.xiyuan_index")
local xiyuan_mailbox = require("service.xiyuan_mailbox")
local xiyuan_account = require("service.xiyuan_account")
local xiyuan_log = require("xiyuan.xiyuan_log")

-- ============================================
-- 搜索服务
-- ============================================

local SearchService = {}
SearchService.__index = SearchService

function _M.create_service(account_id)
    local self = setmetatable({}, SearchService)

    self.account_id = account_id
    self._indexer = nil
    self._search_service = nil
    self._log = xiyuan_log.get_logger("search")

    return self
end

function SearchService:_get_indexer()
    if not self._indexer then
        self._indexer = xiyuan_index.create_mail_indexer()
    end
    return self._indexer
end

function SearchService:_get_search_service()
    if not self._search_service then
        self._search_service = xiyuan_index.create_search_service(self:_get_indexer())
    end
    return self._search_service
end

-- ============================================
-- 搜索方法
-- ============================================

--- 快速搜索
function SearchService:search(query, options)
    options = options or {}

    local results = self:_get_search_service():search(query, {
        sort_by = options.sort_by or "date",
        sort_order = options.sort_order or "desc",
        offset = options.offset,
        limit = options.limit or 50,
    })

    -- 过滤账户
    if self.account_id then
        results.results = self:_filter_by_account(results.results)
    end

    -- 过滤文件夹
    if options.folder then
        results.results = self:_filter_by_folder(results.results, options.folder)
    end

    return results
end

--- 高级搜索
function SearchService:advanced_search(params)
    params = params or {}

    local search_params = {
        subject = params.subject,
        from = params.from,
        to = params.to,
        body = params.body,
        folder = params.folder,
        has_attachment = params.has_attachment,
        sort_by = params.sort_by or "date",
        sort_order = params.sort_order or "desc",
        offset = params.offset,
        limit = params.limit or 50,
    }

    -- 添加日期范围
    if params.after then
        search_params.after = params.after
    end
    if params.before then
        search_params.before = params.before
    end

    return self:_get_search_service():advanced_search(search_params)
end

--- 按发件人搜索
function SearchService:search_by_sender(email)
    return self:advanced_search({from = email})
end

--- 按主题搜索
function SearchService:search_by_subject(subject)
    return self:advanced_search({subject = subject})
end

--- 按日期搜索
function SearchService:search_by_date(start_date, end_date)
    return self:advanced_search({
        after = start_date,
        before = end_date,
    })
end

--- 搜索附件
function SearchService:search_with_attachments()
    return self:advanced_search({has_attachment = true})
end

-- ============================================
-- 过滤器
-- ============================================

function SearchService:_filter_by_account(results)
    local filtered = {}
    for _, msg in ipairs(results) do
        if msg.account_id == self.account_id or not msg.account_id then
            table.insert(filtered, msg)
        end
    end
    return filtered
end

function SearchService:_filter_by_folder(results, folder)
    local filtered = {}
    for _, msg in ipairs(results) do
        if msg.folder == folder then
            table.insert(filtered, msg)
        end
    end
    return filtered
end

-- ============================================
-- 建议
-- ============================================

function SearchService:get_suggestions(partial)
    local service = self:_get_search_service()
    return service:get_suggestions(partial)
end

function SearchService:get_history()
    local service = self:_get_search_service()
    return service:get_history()
end

function SearchService:save_search(name, query)
    local service = self:_get_search_service()
    return service:save_search(name, query)
end

return _M
