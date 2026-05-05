--[[
XiYuanPluginStore.lua - XiYuan 插件商店客户端

汐源邮箱 - 潮汐之源，连接无限

插件商店客户端，提供用户界面和操作接口。
]]

local setmetatable = setmetatable
local pairs = pairs
local type = type
local pcall = pcall
local ipairs = ipairs
local table = table
local string = string
local os = os

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPluginStore - 插件商店类
-- @type XiYuanPluginStore
local XiYuanPluginStore = {}
XiYuanPluginStore.__index = XiYuanPluginStore
XiYuanPluginStore.__name = "XiYuanPluginStore"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 视图类型
XiYuanPluginStore.VIEW = {
    BROWSE = "browse",           -- 浏览视图
    INSTALLED = "installed",     -- 已安装视图
    UPDATES = "updates",         -- 更新视图
    SEARCH = "search",           -- 搜索视图
    DETAIL = "detail",           -- 详情视图
}

--- 排序方式
XiYuanPluginStore.SORT = {
    POPULAR = "popular",         -- 最受欢迎
    RATING = "rating",          -- 评分最高
    NEWEST = "newest",          -- 最新
    NAME = "name",              -- 名称
    INSTALLED = "installed",     -- 已安装优先
}

--- 过滤器
XiYuanPluginStore.FILTER = {
    ALL = "all",                 -- 全部
    FREE = "free",               -- 免费
    PAID = "paid",               -- 付费
    POPULAR = "popular",         -- 热门
    EDITORS_CHOICE = "editors_choice",  -- 编辑推荐
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建插件商店实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanPluginStore 商店实例 @en Create new instance
function XiYuanPluginStore.new(options)
    local self = setmetatable({}, XiYuanPluginStore)

    -- 市场引用
    self._market = options and options.market

    -- 注册表引用
    self._registry = options and options.registry

    -- 当前视图
    self._current_view = XiYuanPluginStore.VIEW.BROWSE

    -- 视图状态
    self._state = {
        page = 1,
        page_size = 20,
        category = nil,
        sort_by = XiYuanPluginStore.SORT.POPULAR,
        filter = XiYuanPluginStore.FILTER.ALL,
        search_query = "",
        selected_plugin = nil,
    }

    -- 缓存
    self._cache = {
        browse = {},
        installed = {},
        updates = {},
    }

    -- 事件处理器
    self._event_handlers = {
        view_changed = {},
        plugin_selected = {},
        action_completed = {},
        error = {},
    }

    return self
end

------------------------------------------------------------------------------
-- 视图管理
------------------------------------------------------------------------------

--- 获取当前视图 @en Get current view
-- @treturn string 当前视图类型
function XiYuanPluginStore:get_view()
    return self._current_view
end

--- 切换视图 @en Set view
-- @tparam string view 视图类型
-- @tparam table options 视图选项
function XiYuanPluginStore:set_view(view, options)
    options = options or {}

    local old_view = self._current_view
    self._current_view = view

    -- 重置状态
    self._state.page = options.page or 1
    self._state.category = options.category
    self._state.search_query = options.search_query or ""

    -- 触发事件
    self:_emit("view_changed", view, old_view)
end

--- 获取视图标题
-- @treturn string 视图标题
--- 获取视图标题 @en Get view title
-- @treturn string 视图标题
function XiYuanPluginStore:get_view_title()
    local titles = {
        [XiYuanPluginStore.VIEW.BROWSE] = "插件市场",
        [XiYuanPluginStore.VIEW.INSTALLED] = "已安装",
        [XiYuanPluginStore.VIEW.UPDATES] = "可用更新",
        [XiYuanPluginStore.VIEW.SEARCH] = "搜索结果",
        [XiYuanPluginStore.VIEW.DETAIL] = "插件详情",
    }
    return titles[self._current_view] or ""
end

--- 获取视图内容
-- @treturn table, string 视图内容和错误信息
--- 获取视图内容 @en Get view content
-- @treturn table 视图内容
function XiYuanPluginStore:get_view_content()
    local view = self._current_view

    if view == XiYuanPluginStore.VIEW.BROWSE then
        return self:_get_browse_content()
    elseif view == XiYuanPluginStore.VIEW.INSTALLED then
        return self:_get_installed_content()
    elseif view == XiYuanPluginStore.VIEW.UPDATES then
        return self:_get_updates_content()
    elseif view == XiYuanPluginStore.VIEW.SEARCH then
        return self:_get_search_content()
    elseif view == XiYuanPluginStore.VIEW.DETAIL then
        return self:_get_detail_content()
    end

    return {}, nil
end

------------------------------------------------------------------------------
-- 视图内容获取
------------------------------------------------------------------------------

--- 获取浏览视图内容
-- @treturn table, string 内容和错误信息
--- 获取浏览视图内容 @en Get browse view content
-- @treturn table 视图内容
function XiYuanPluginStore:_get_browse_content()
    if not self._market then
        return {}, "Market not set"
    end

    local options = {
        page = self._state.page,
        page_size = self._state.page_size,
        category = self._state.category,
        sort_by = self._state.sort_by,
    }

    local plugins, err = self._market:get_plugins(options)
    return {
        plugins = plugins or {},
        page = self._state.page,
        page_size = self._state.page_size,
        has_more = #(plugins or {}) >= self._state.page_size,
    }, err
end

--- 获取已安装视图内容
-- @treturn table, string 内容和错误信息
--- 获取已安装视图内容 @en Get installed view content
-- @treturn table 视图内容
function XiYuanPluginStore:_get_installed_content()
    if not self._registry then
        return {}, "Registry not set"
    end

    local plugins = self._registry:get_all()

    -- 按类型分组
    local by_category = {}
    for _, plugin in ipairs(plugins) do
        local cat = plugin.category or "other"
        if not by_category[cat] then
            by_category[cat] = {}
        end
        table.insert(by_category[cat], plugin)
    end

    return {
        plugins = plugins,
        by_category = by_category,
        total = #plugins,
    }, nil
end

--- 获取更新视图内容
-- @treturn table, string 内容和错误信息
--- 获取更新视图内容 @en Get updates view content
-- @treturn table 视图内容
function XiYuanPluginStore:_get_updates_content()
    if not self._market then
        return {}, "Market not set"
    end

    local updates, err = self._market:check_all_updates()
    return {
        updates = updates or {},
        has_updates = #(updates or {}) > 0,
    }, err
end

--- 获取搜索视图内容
-- @treturn table, string 内容和错误信息
--- 获取搜索视图内容 @en Get search view content
-- @treturn table 视图内容
function XiYuanPluginStore:_get_search_content()
    if not self._market then
        return {}, "Market not set"
    end

    if not self._state.search_query or self._state.search_query == "" then
        return { plugins = {}, query = "" }, nil
    end

    local plugins, err = self._market:search(self._state.search_query, {
        page = self._state.page,
        page_size = self._state.page_size,
    })

    return {
        plugins = plugins or {},
        query = self._state.search_query,
        page = self._state.page,
        has_more = #(plugins or {}) >= self._state.page_size,
    }, err
end

--- 获取详情视图内容
-- @treturn table, string 内容和错误信息
--- 获取详情视图内容 @en Get detail view content
-- @treturn table 视图内容
function XiYuanPluginStore:_get_detail_content()
    if not self._state.selected_plugin then
        return {}, "No plugin selected"
    end

    if not self._market then
        return {}, "Market not set"
    end

    local plugin_id = self._state.selected_plugin
    local plugin, err = self._market:get_plugin(plugin_id)
    if err then
        return {}, err
    end

    -- 获取评分和评论
    local rating, _ = self._market:get_rating(plugin_id)
    local reviews, _ = self._market:get_reviews(plugin_id)

    return {
        plugin = plugin,
        rating = rating,
        reviews = reviews,
    }, nil
end

------------------------------------------------------------------------------
-- 分页
------------------------------------------------------------------------------

--- 下一页
-- @treturn boolean 是否有下一页
--- 下一页 @en Next page
-- @treturn boolean 是否成功
function XiYuanPluginStore:next_page()
    local content, _ = self:get_view_content()
    if content.has_more then
        self._state.page = self._state.page + 1
        return true
    end
    return false
end

--- 上一页
-- @treturn boolean 是否有上一页
--- 上一页 @en Previous page
-- @treturn boolean 是否成功
function XiYuanPluginStore:prev_page()
    if self._state.page > 1 then
        self._state.page = self._state.page - 1
        return true
    end
    return false
end

--- 跳转到页
-- @tparam integer page 页码
--- 跳转到页面 @en Go to page
-- @tparam number page 页码
-- @treturn boolean 是否成功
function XiYuanPluginStore:go_to_page(page)
    self._state.page = math.max(1, page)
end

--- 获取分页信息
-- @treturn table 分页信息
--- 获取分页信息 @en Get pagination info
-- @treturn table 分页信息
function XiYuanPluginStore:get_pagination()
    local content, _ = self:get_view_content()
    return {
        current = self._state.page,
        page_size = self._state.page_size,
        has_more = content.has_more or false,
    }
end

------------------------------------------------------------------------------
-- 搜索
------------------------------------------------------------------------------

--- 执行搜索 @en Search
-- @tparam string query 搜索关键词
function XiYuanPluginStore:search(query)
    self._state.search_query = query
    self._state.page = 1
    self:set_view(XiYuanPluginStore.VIEW.SEARCH)
end

--- 清除搜索
--- 清除搜索 @en Clear search
function XiYuanPluginStore:clear_search()
    self._state.search_query = ""
    self._state.page = 1
end

------------------------------------------------------------------------------
-- 插件选择
------------------------------------------------------------------------------

--- 选择插件
-- @tparam string plugin_id 插件 ID
--- 选择插件 @en Select plugin
-- @tparam string plugin_id 插件 ID
function XiYuanPluginStore:select_plugin(plugin_id)
    self._state.selected_plugin = plugin_id
    self:set_view(XiYuanPluginStore.VIEW.DETAIL)
    self:_emit("plugin_selected", plugin_id)
end

--- 取消选择
--- 取消选择插件 @en Deselect plugin
function XiYuanPluginStore:deselect_plugin()
    self._state.selected_plugin = nil
    self:set_view(XiYuanPluginStore.VIEW.BROWSE)
end

--- 获取选中的插件
-- @treturn string|nil 插件 ID
--- 获取选中的插件 @en Get selected plugin
-- @treturn table 选中的插件
function XiYuanPluginStore:get_selected_plugin()
    return self._state.selected_plugin
end

------------------------------------------------------------------------------
-- 插件操作
------------------------------------------------------------------------------

--- 安装插件 @en Install
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误信息
--- 安装插件 @en Install plugin
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误
function XiYuanPluginStore:install(plugin_id)
    if not self._market then
        return false, "Market not set"
    end

    local ok, err = self._market:install(plugin_id)
    if ok then
        self:_emit("action_completed", "install", plugin_id)
    else
        self:_emit("error", "install", plugin_id, err)
    end

    return ok, err
end

--- 卸载插件
-- @tparam string plugin_id 插件 ID @en Uninstall
-- @tparam boolean force 强制卸载
-- @treturn boolean, string 是否成功和错误信息
--- 卸载插件 @en Uninstall plugin
-- @tparam string plugin_id 插件 ID
-- @tparam[opt] boolean force 强制卸载
-- @treturn boolean, string 是否成功和错误
function XiYuanPluginStore:uninstall(plugin_id, force)
    if not self._market then
        return false, "Market not set"
    end

    local ok, err = self._market:uninstall(plugin_id, { force = force })
    if ok then
        self:_emit("action_completed", "uninstall", plugin_id)
    else
        self:_emit("error", "uninstall", plugin_id, err)
    end

    return ok, err
end

--- 更新插件 @en Update
-- @tparam string plugin_id 插件 ID @en Update
-- @treturn boolean, string 是否成功和错误信息 @en Update
--- 更新插件 @en Update plugin
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误
function XiYuanPluginStore:update(plugin_id)
    if not self._market then
        return false, "Market not set"
    end

    local ok, err = self._market:update(plugin_id)
    if ok then
        self:_emit("action_completed", "update", plugin_id)
    else
        self:_emit("error", "update", plugin_id, err)
    end

    return ok, err
end

--- 更新所有插件
-- @treturn boolean, string 是否成功和错误信息
--- 全部更新 @en Update all plugins
-- @treturn table, table 更新结果和错误
function XiYuanPluginStore:update_all()
    if not self._market then
        return false, "Market not set"
    end

    local updates, _ = self._market:check_all_updates()
    local errors = {}

    for _, update_info in ipairs(updates or {}) do
        local ok, err = self._market:update(update_info.plugin_id)
        if not ok then
            table.insert(errors, update_info.plugin_id .. ": " .. err)
        end
    end

    if #errors > 0 then
        return false, table.concat(errors, "; ")
    end

    return true, nil
end

--- 启用插件 @en Enable
-- @tparam string plugin_id 插件 ID @en Enable
-- @treturn boolean, string 是否成功和错误信息 @en Enable
--- 启用插件 @en Enable plugin
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误
function XiYuanPluginStore:enable(plugin_id)
    if not self._registry then
        return false, "Registry not set"
    end

    return self._registry:enable(plugin_id)
end

--- 禁用插件 @en Disable
-- @tparam string plugin_id 插件 ID @en Disable
-- @treturn boolean, string 是否成功和错误信息 @en Disable
--- 禁用插件 @en Disable plugin
-- @tparam string plugin_id 插件 ID
-- @treturn boolean, string 是否成功和错误
function XiYuanPluginStore:disable(plugin_id)
    if not self._registry then
        return false, "Registry not set"
    end

    return self._registry:disable(plugin_id)
end

------------------------------------------------------------------------------
-- 排序和过滤
------------------------------------------------------------------------------

--- 设置排序方式
-- @tparam string sort_by 排序方式
--- 设置排序 @en Set sort option
-- @tparam string sort_by 排序字段
function XiYuanPluginStore:set_sort(sort_by)
    self._state.sort_by = sort_by
    self._state.page = 1
end

--- 设置过滤器
-- @tparam string filter 过滤器
--- 设置过滤器 @en Set filter option
-- @tparam table filter 过滤器
function XiYuanPluginStore:set_filter(filter)
    self._state.filter = filter
    self._state.page = 1
end

--- 设置分类
-- @tparam string|nil category 分类 ID
--- 设置分类 @en Set category
-- @tparam string category 分类
function XiYuanPluginStore:set_category(category)
    self._state.category = category
    self._state.page = 1
end

--- 获取当前状态
-- @treturn table 当前状态
--- 获取状态 @en Get state
-- @treturn table 状态
function XiYuanPluginStore:get_state()
    return {
        view = self._current_view,
        page = self._state.page,
        category = self._state.category,
        sort_by = self._state.sort_by,
        filter = self._state.filter,
        search_query = self._state.search_query,
        selected_plugin = self._state.selected_plugin,
    }
end

------------------------------------------------------------------------------
-- 分类
------------------------------------------------------------------------------

--- 获取分类列表
-- @treturn table, string 分类列表和错误信息
--- 获取分类列表 @en Get categories
-- @treturn table 分类列表
function XiYuanPluginStore:get_categories()
    if not self._market then
        return {}, "Market not set"
    end

    return self._market:get_categories()
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------ @en Register listener

--- 注册事件处理器 @en Register listener
-- @tparam string event 事件名称 @en Register listener
-- @tparam function handler 事件处理器 @en Register listener
--- 注册事件 @en Register event handler
-- @tparam string event 事件名
-- @tparam function handler 处理函数
function XiYuanPluginStore:on(event, handler)
    if self._event_handlers[event] then
        table.insert(self._event_handlers[event], handler)
    end
end

--- 移除事件处理器 @en Remove listener
-- @tparam string event 事件名称 @en Remove listener
-- @tparam function handler 事件处理器 @en Remove listener
--- 注销事件 @en Unregister event handler
-- @tparam string event 事件名
-- @tparam[opt] function handler 处理函数
function XiYuanPluginStore:off(event, handler)
    if self._event_handlers[event] then
        for i, h in ipairs(self._event_handlers[event]) do
            if h == handler then
                table.remove(self._event_handlers[event], i)
                break
            end
        end
    end
end

--- 触发事件
-- @tparam string event 事件名称
-- @param ... 事件参数
--- 触发事件 @en Emit event
-- @tparam string event 事件名
-- @param ... 参数
function XiYuanPluginStore:_emit(event, ...)
    if self._event_handlers[event] then
        for _, handler in ipairs(self._event_handlers[event]) do
            pcall(handler, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计信息
-- @treturn table 统计信息
--- 获取统计信息 @en Get statistics
-- @treturn table 统计信息
function XiYuanPluginStore:get_stats()
    local stats = {
        total_installed = 0,
        total_updates = 0,
        by_category = {},
    }

    if self._registry then
        local plugins = self._registry:get_all()
        stats.total_installed = #plugins

        for _, plugin in ipairs(plugins) do
            local cat = plugin.category or "other"
            stats.by_category[cat] = (stats.by_category[cat] or 0) + 1
        end
    end

    if self._market then
        local updates, _ = self._market:check_all_updates()
        stats.total_updates = #(updates or {})
    end

    return stats
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPluginStore
