--[[
    XiYuanPluginStore.lua - 插件商店控制器（薄封装层）
    -- @module XiYuanPluginStore

    V3.5.2: UI 控制逻辑迁移到 Flutter (PluginStoreService + PluginManagerPage)。
    保留常量表和 OOP API 供 Lua 侧兼容调用。
]]

local setmetatable = setmetatable
local pairs = pairs
local ipairs = ipairs
local type = type
local pcall = pcall
local table = table
local math = math

local XiYuanPluginStore = {}
XiYuanPluginStore.__index = XiYuanPluginStore
XiYuanPluginStore.__name = "XiYuanPluginStore"

------------------------------------------------------------------------------
-- 常量 (保留供 Lua 侧引用)
------------------------------------------------------------------------------

XiYuanPluginStore.VIEW = {
    BROWSE    = "browse",
    INSTALLED = "installed",
    UPDATES   = "updates",
    SEARCH    = "search",
    DETAIL    = "detail",
}

XiYuanPluginStore.SORT = {
    POPULAR   = "popular",
    RATING    = "rating",
    NEWEST    = "newest",
    NAME      = "name",
    INSTALLED = "installed",
}

XiYuanPluginStore.FILTER = {
    ALL            = "all",
    FREE           = "free",
    PAID           = "paid",
    POPULAR        = "popular",
    EDITORS_CHOICE = "editors_choice",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

function XiYuanPluginStore.new(options)
    local self = setmetatable({}, XiYuanPluginStore)
    self._market   = options and options.market
    self._registry = options and options.registry
    self._current_view = XiYuanPluginStore.VIEW.BROWSE
    self._state = {
        page = 1, page_size = 20,
        category = nil,
        sort_by  = XiYuanPluginStore.SORT.POPULAR,
        filter   = XiYuanPluginStore.FILTER.ALL,
        search_query    = "",
        selected_plugin = nil,
    }
    self._cache = { browse = {}, installed = {}, updates = {} }
    self._event_handlers = {
        view_changed = {}, plugin_selected = {},
        action_completed = {}, error = {},
    }
    return self
end

------------------------------------------------------------------------------
-- 视图管理
------------------------------------------------------------------------------

function XiYuanPluginStore:get_view()       return self._current_view end
function XiYuanPluginStore:get_view_title()
    local titles = {
        [XiYuanPluginStore.VIEW.BROWSE]    = "插件市场",
        [XiYuanPluginStore.VIEW.INSTALLED] = "已安装",
        [XiYuanPluginStore.VIEW.UPDATES]   = "可用更新",
        [XiYuanPluginStore.VIEW.SEARCH]    = "搜索结果",
        [XiYuanPluginStore.VIEW.DETAIL]    = "插件详情",
    }
    return titles[self._current_view] or ""
end

function XiYuanPluginStore:set_view(view, options)
    options = options or {}
    local old = self._current_view
    self._current_view = view
    self._state.page = options.page or 1
    self._state.category = options.category
    self._state.search_query = options.search_query or ""
    self:_emit("view_changed", view, old)
end

function XiYuanPluginStore:get_view_content()
    local v = self._current_view
    if v == XiYuanPluginStore.VIEW.BROWSE    then return self:_get_browse_content() end
    if v == XiYuanPluginStore.VIEW.INSTALLED then return self:_get_installed_content() end
    if v == XiYuanPluginStore.VIEW.UPDATES   then return self:_get_updates_content() end
    if v == XiYuanPluginStore.VIEW.SEARCH    then return self:_get_search_content() end
    if v == XiYuanPluginStore.VIEW.DETAIL    then return self:_get_detail_content() end
    return {}, nil
end

function XiYuanPluginStore:_get_browse_content()
    if not self._market then return {}, "Market not set" end
    local plugins, err = self._market:get_plugins({
        page = self._state.page,
        page_size = self._state.page_size,
        category = self._state.category,
        sort_by = self._state.sort_by,
    })
    return {
        plugins = plugins or {},
        page = self._state.page,
        page_size = self._state.page_size,
        has_more = #(plugins or {}) >= self._state.page_size,
    }, err
end

function XiYuanPluginStore:_get_installed_content()
    if not self._registry then return {}, "Registry not set" end
    local plugins = self._registry:get_all()
    local by_category = {}
    for _, p in ipairs(plugins) do
        local cat = p.category or "other"
        if not by_category[cat] then by_category[cat] = {} end
        table.insert(by_category[cat], p)
    end
    return { plugins = plugins, by_category = by_category, total = #plugins }, nil
end

function XiYuanPluginStore:_get_updates_content()
    if not self._market then return {}, "Market not set" end
    local updates, err = self._market:check_all_updates()
    return { updates = updates or {}, has_updates = #(updates or {}) > 0 }, err
end

function XiYuanPluginStore:_get_search_content()
    if not self._market then return {}, "Market not set" end
    if not self._state.search_query or self._state.search_query == "" then
        return { plugins = {}, query = "" }, nil
    end
    local plugins, err = self._market:search(self._state.search_query, {
        page = self._state.page, page_size = self._state.page_size,
    })
    return {
        plugins = plugins or {},
        query = self._state.search_query,
        page = self._state.page,
        has_more = #(plugins or {}) >= self._state.page_size,
    }, err
end

function XiYuanPluginStore:_get_detail_content()
    if not self._state.selected_plugin then return {}, "No plugin selected" end
    if not self._market then return {}, "Market not set" end
    local id = self._state.selected_plugin
    local plugin, err = self._market:get_plugin(id)
    if err then return {}, err end
    local rating = self._market:get_rating(id)
    local reviews = self._market:get_reviews(id)
    return { plugin = plugin, rating = rating, reviews = reviews }, nil
end

------------------------------------------------------------------------------
-- 分页 / 搜索 / 选择
------------------------------------------------------------------------------

function XiYuanPluginStore:next_page()
    local content = self:get_view_content()
    if content.has_more then self._state.page = self._state.page + 1; return true end
    return false
end

function XiYuanPluginStore:prev_page()
    if self._state.page > 1 then self._state.page = self._state.page - 1; return true end
    return false
end

function XiYuanPluginStore:go_to_page(page)
    self._state.page = math.max(1, page)
end

function XiYuanPluginStore:get_pagination()
    local content = self:get_view_content()
    return { current = self._state.page, page_size = self._state.page_size,
             has_more = content.has_more or false }
end

function XiYuanPluginStore:search(query)
    self._state.search_query = query
    self._state.page = 1
    self:set_view(XiYuanPluginStore.VIEW.SEARCH)
end

function XiYuanPluginStore:clear_search()
    self._state.search_query = ""
    self._state.page = 1
end

function XiYuanPluginStore:select_plugin(plugin_id)
    self._state.selected_plugin = plugin_id
    self:set_view(XiYuanPluginStore.VIEW.DETAIL)
    self:_emit("plugin_selected", plugin_id)
end

function XiYuanPluginStore:deselect_plugin()
    self._state.selected_plugin = nil
    self:set_view(XiYuanPluginStore.VIEW.BROWSE)
end

function XiYuanPluginStore:get_selected_plugin()
    return self._state.selected_plugin
end

------------------------------------------------------------------------------
-- 插件操作
------------------------------------------------------------------------------

function XiYuanPluginStore:install(plugin_id)
    if not self._market then return false, "Market not set" end
    local ok, err = self._market:install(plugin_id)
    if ok then self:_emit("action_completed", "install", plugin_id)
    else self:_emit("error", "install", plugin_id, err) end
    return ok, err
end

function XiYuanPluginStore:uninstall(plugin_id, force)
    if not self._market then return false, "Market not set" end
    local ok, err = self._market:uninstall(plugin_id, { force = force })
    if ok then self:_emit("action_completed", "uninstall", plugin_id)
    else self:_emit("error", "uninstall", plugin_id, err) end
    return ok, err
end

function XiYuanPluginStore:update(plugin_id)
    if not self._market then return false, "Market not set" end
    local ok, err = self._market:update(plugin_id)
    if ok then self:_emit("action_completed", "update", plugin_id)
    else self:_emit("error", "update", plugin_id, err) end
    return ok, err
end

function XiYuanPluginStore:update_all()
    if not self._market then return false, "Market not set" end
    local updates = self._market:check_all_updates()
    local errors = {}
    for _, info in ipairs(updates or {}) do
        local ok, err = self._market:update(info.plugin_id)
        if not ok then table.insert(errors, info.plugin_id .. ": " .. err) end
    end
    if #errors > 0 then return false, table.concat(errors, "; ") end
    return true, nil
end

function XiYuanPluginStore:enable(plugin_id)
    if not self._registry then return false, "Registry not set" end
    return self._registry:enable(plugin_id)
end

function XiYuanPluginStore:disable(plugin_id)
    if not self._registry then return false, "Registry not set" end
    return self._registry:disable(plugin_id)
end

------------------------------------------------------------------------------
-- 排序 / 过滤 / 分类
------------------------------------------------------------------------------

function XiYuanPluginStore:set_sort(sort_by)
    self._state.sort_by = sort_by; self._state.page = 1
end

function XiYuanPluginStore:set_filter(filter)
    self._state.filter = filter; self._state.page = 1
end

function XiYuanPluginStore:set_category(category)
    self._state.category = category; self._state.page = 1
end

function XiYuanPluginStore:get_state()
    return {
        view = self._current_view, page = self._state.page,
        category = self._state.category, sort_by = self._state.sort_by,
        filter = self._state.filter, search_query = self._state.search_query,
        selected_plugin = self._state.selected_plugin,
    }
end

function XiYuanPluginStore:get_categories()
    if not self._market then return {}, "Market not set" end
    return self._market:get_categories()
end

------------------------------------------------------------------------------
-- 事件
------------------------------------------------------------------------------

function XiYuanPluginStore:on(event, handler)
    if self._event_handlers[event] then
        table.insert(self._event_handlers[event], handler)
    end
end

function XiYuanPluginStore:off(event, handler)
    if self._event_handlers[event] then
        for i, h in ipairs(self._event_handlers[event]) do
            if h == handler then table.remove(self._event_handlers[event], i); break end
        end
    end
end

function XiYuanPluginStore:_emit(event, ...)
    if self._event_handlers[event] then
        for _, h in ipairs(self._event_handlers[event]) do pcall(h, ...) end
    end
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

function XiYuanPluginStore:get_stats()
    local stats = { total_installed = 0, total_updates = 0, by_category = {} }
    if self._registry then
        local plugins = self._registry:get_all()
        stats.total_installed = #plugins
        for _, p in ipairs(plugins) do
            local cat = p.category or "other"
            stats.by_category[cat] = (stats.by_category[cat] or 0) + 1
        end
    end
    if self._market then
        local updates = self._market:check_all_updates()
        stats.total_updates = #(updates or {})
    end
    return stats
end

return XiYuanPluginStore
