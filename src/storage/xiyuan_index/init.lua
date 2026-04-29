---
--- 汐源邮箱索引系统模块入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Index",
}

-- ============================================
-- 子模块
-- ============================================

_M.indexer = require("storage.xiyuan_index.indexer")
_M.search = require("storage.xiyuan_index.search")
_M.fields = require("storage.xiyuan_index.fields")

-- ============================================
-- 常量导出
-- ============================================

_M.FIELD_TYPES = _M.fields.FIELD_TYPES
_M.MAIL_FIELDS = _M.fields.MAIL_FIELDS
_M.QUICK_SEARCH = _M.fields.QUICK_SEARCH

-- ============================================
-- 工厂函数
-- ============================================

--- 创建索引器
function _M.create_indexer(options)
    return _M.indexer.create_indexer(options)
end

--- 创建搜索服务
function _M.create_search_service(indexer)
    return _M.search.create_service(indexer)
end

-- ============================================
-- 便捷函数
-- ============================================

--- 创建默认邮件索引器
function _M.create_mail_indexer(data_path)
    return _M.indexer.create_indexer({
        data_path = data_path or "./data/index",
        index_full_text = true,
        index_attachments = true,
    })
end

--- 搜索邮件
function _M.search_mail(indexer, query)
    return indexer:search(query)
end

--- 高级搜索
function _M.advanced_search(indexer, params)
    local service = _M.search.create_service(indexer)
    return service:advanced_search(params)
end

--- 索引单封邮件
function _M.index_message(indexer, message)
    return indexer:index_message(message)
end

--- 批量索引邮件
function _M.index_messages(indexer, messages)
    local count = 0
    for _, message in ipairs(messages) do
        local ok = indexer:index_message(message)
        if ok then count = count + 1 end
    end
    return count
end

--- 删除邮件索引
function _M.remove_message(indexer, uid)
    return indexer:remove_message(uid)
end

--- 保存索引
function _M.save_index(indexer)
    return indexer:save()
end

--- 加载索引
function _M.load_index(indexer)
    return indexer:load()
end

--- 获取索引统计
function _M.get_index_stats(indexer)
    return indexer:get_stats()
end

-- ============================================
-- 字段操作
-- ============================================

--- 获取字段定义
function _M.get_field(name)
    return _M.fields.get_field(name)
end

--- 检查字段是否存在
function _M.has_field(name)
    return _M.fields.has_field(name)
end

--- 获取所有字段
function _M.get_all_fields()
    return _M.fields.get_all_fields()
end

--- 获取可排序字段
function _M.get_sortable_fields()
    return _M.fields.get_sortable_fields()
end

--- 获取可搜索字段
function _M.get_searchable_fields()
    return _M.fields.get_searchable_fields()
end

--- 验证字段值
function _M.validate_field(name, value)
    return _M.fields.validate_field(name, value)
end

--- 解析字段别名
function _M.resolve_alias(field_name)
    return _M.fields.resolve_alias(field_name)
end

-- ============================================
-- 搜索辅助
-- ============================================

--- 执行快捷搜索
function _M.quick_search(query)
    return _M.fields.quick_search(query)
end

--- 解析搜索查询
function _M.parse_query(query_str)
    local search_module = _M.search
    local parser = search_module.create_service():parser
    return parser:parse(query_str)
end

-- ============================================
-- 搜索建议
-- ============================================

--- 搜索建议回调
function _M.get_suggestions(service, partial)
    return service:get_suggestions(partial)
end

--- 获取搜索历史
function _M.get_search_history(service)
    return service:get_history()
end

--- 保存搜索
function _M.save_search(service, name, query)
    return service:save_search(name, query)
end

--- 获取保存的搜索
function _M.get_saved_searches(service)
    return service:get_saved_searches()
end

return _M
