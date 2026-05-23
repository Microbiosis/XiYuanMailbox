--[[
XiYuanSearchIndex.lua - 搜索索引（薄封装层）

V3.5.2: 委托给 Rust ext.db (tantivy 全文检索) 实现。
消除纯 Lua 倒排索引（~600 行）。
]]

local XiYuanSearchIndex = {}
XiYuanSearchIndex.__index = XiYuanSearchIndex

-- 索引状态（兼容旧 API）
XiYuanSearchIndex.STATUS = {
    IDLE = "idle",
    INDEXING = "indexing",
    ERROR = "error",
}

-- 分词器模式（兼容旧 API，实际由 tantivy 处理）
XiYuanSearchIndex.TOKENIZERS = {
    SIMPLE = "simple",
    UNICODE = "unicode",
    ALPHA = "alpha",
}

--- 创建搜索索引实例
function XiYuanSearchIndex.new(options)
    local self = setmetatable({}, XiYuanSearchIndex)
    self._options = options or {}
    self._status = XiYuanSearchIndex.STATUS.IDLE
    return self
end

--- 初始化索引（Rust tantivy 自动初始化）
function XiYuanSearchIndex:init()
    self._status = XiYuanSearchIndex.STATUS.IDLE
    return true
end

--- 添加文档到索引（委托给 ext.db.put_mail）
function XiYuanSearchIndex:add_document(doc)
    if doc and doc.id then
        ext.db.put_mail(doc)
    end
end

--- 更新文档（委托给 ext.db.patch_mail_meta）
function XiYuanSearchIndex:update_document(id, updates)
    if id and updates then
        ext.db.patch_mail_meta(id, updates)
    end
end

--- 删除文档（委托给 ext.db.delete_mail）
function XiYuanSearchIndex:remove_document(id)
    if id then
        ext.db.delete_mail(id)
    end
end

--- 搜索索引（委托给 ext.db.search）
function XiYuanSearchIndex:search(query, options)
    local rust_query = {}
    if type(query) == "string" then
        rust_query.text = query
    elseif type(query) == "table" then
        rust_query = query
    end
    if options then
        rust_query.limit = options.limit or rust_query.limit
        rust_query.offset = options.offset or rust_query.offset
    end
    return ext.db.search(rust_query)
end

--- 获取索引统计信息
function XiYuanSearchIndex:stats()
    return {
        status = self._status,
        backend = "tantivy",
    }
end

--- 清空索引（由 Rust 侧管理，此处为空操作）
function XiYuanSearchIndex:clear()
    -- tantivy 索引由 Rust 侧管理
end

return XiYuanSearchIndex
