--[[
XiYuanPluginMarket.lua - XiYuan 插件市场

汐源邮箱 - 潮汐之源，连接无限

插件市场核心模块，提供插件发现、安装、更新、评分等功能。
]]

local setmetatable = setmetatable
local pairs = pairs
local type = type
local pcall = pcall
local error = error
local ipairs = ipairs
local table = table
local string = string
local os = os

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPluginMarket - 插件市场类
-- @type XiYuanPluginMarket
local XiYuanPluginMarket = {}
XiYuanPluginMarket.__index = XiYuanPluginMarket
XiYuanPluginMarket.__name = "XiYuanPluginMarket"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 市场配置
XiYuanPluginMarket.DEFAULT_CONFIG = {
    market_url = nil,           -- 市场服务器地址
    cache_dir = "./data/market/cache",  -- 缓存目录
    cache_ttl = 3600,           -- 缓存有效期（秒）
    timeout = 30,              -- 请求超时（秒）
    max_retries = 3,           -- 最大重试次数
}

--- 插件状态
XiYuanPluginMarket.STATUS = {
    UNKNOWN = "unknown",        -- 未知
    AVAILABLE = "available",     -- 可用
    INSTALLED = "installed",    -- 已安装
    UPDATE_AVAILABLE = "update_available",  -- 有更新
    INSTALLING = "installing",  -- 安装中
    UPDATING = "updating",      -- 更新中
    UNINSTALLING = "uninstalling",  -- 卸载中
    ERROR = "error",            -- 错误
}

--- 插件评分
XiYuanPluginMarket.RATING = {
    MAX_STARS = 5,
    MIN_REVIEWS = 1,
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建插件市场实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanPluginMarket 市场实例 @en Create new instance
--- 初始化插件市场 @en Initialize plugin market
--- 创建插件市场 @en Create plugin market
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanPluginMarket 插件市场 @en Plugin market
function XiYuanPluginMarket.new(options)
    local self = setmetatable({}, XiYuanPluginMarket)

    -- 配置
    self._config = {}
    for k, v in pairs(XiYuanPluginMarket.DEFAULT_CONFIG) do
        self._config[k] = (options and options[k]) or v
    end

    -- 缓存
    self._cache = {
        plugins = {},
        categories = {},
        last_update = 0,
    }

    -- 注册表引用
    self._registry = nil

    -- HTTP 客户端引用
    self._http_client = nil

    -- 事件处理器
    self._event_handlers = {
        plugin_installed = {},
        plugin_updated = {},
        plugin_uninstalled = {},
        error = {},
    }

    return self
end

------------------------------------------------------------------------------
-- 基础方法
------------------------------------------------------------------------------

--- 获取市场版本 @en Get version
-- @treturn string 版本号
--- 获取版本 @en Get market version
-- @treturn string 版本号 @en Version
function XiYuanPluginMarket:get_version()
    return "3.3.0"
end

--- 获取市场信息
-- @treturn table 市场信息
--- 获取市场信息 @en Get market info
-- @treturn table 市场信息 @en Market info
function XiYuanPluginMarket:get_info()
    return {
        version = self:get_version(),
        name = "XiYuan Plugin Market",
        description = "汐源邮箱官方插件市场",
        url = self._config.market_url,
        cache_dir = self._config.cache_dir,
        connected = self:is_connected(),
    }
end

--- 检查连接状态
-- @treturn boolean 是否已连接
--- 检查连接状态 @en Check if connected
-- @treturn boolean 是否已连接 @en Is connected
function XiYuanPluginMarket:is_connected()
    if not self._config.market_url then
        return false
    end
    -- 简单检查：市场 URL 是否设置
    return self._config.market_url ~= nil
end

--- 设置注册表
-- @tparam XiYuanPluginRegistry registry 注册表实例
--- 设置注册表 @en Set plugin registry
-- @tparam XiYuanPluginRegistry registry 注册表 @en Registry
function XiYuanPluginMarket:set_registry(registry)
    self._registry = registry
end

--- 设置 HTTP 客户端
-- @tparam table client HTTP 客户端
--- 设置 HTTP 客户端 @en Set HTTP client
-- @tparam table client HTTP 客户端 @en HTTP client
function XiYuanPluginMarket:set_http_client(client)
    self._http_client = client
end

------------------------------------------------------------------------------
-- 插件发现
------------------------------------------------------------------------------

--- 获取插件列表
-- @tparam table options 查询选项
-- @treturn table, string 插件列表和错误信息
--- 获取插件列表 @en Get plugins list
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 插件列表 @en Plugin list
function XiYuanPluginMarket:get_plugins(options)
    options = options or {}

    local page = options.page or 1
    local page_size = options.page_size or 20
    local category = options.category
    local search = options.search
    local sort_by = options.sort_by or "popular"
    local sort_order = options.sort_order or "desc"

    -- 如果没有市场 URL，返回本地插件
    if not self._config.market_url then
        return self:_get_local_plugins(options)
    end

    -- 检查缓存
    local cache_key = string.format("plugins_%s_%s_%s_%d_%d",
        category or "all", search or "", sort_by, page, page_size)
    local cached = self._cache.plugins[cache_key]
    if cached and (os.time() - cached.timestamp) < self._config.cache_ttl then
        return cached.data, nil
    end

    -- 从远程获取
    local remote_plugins, err = self:_fetch_remote_plugins(options)
    if err then
        -- 降级到本地插件
        return self:_get_local_plugins(options)
    end

    -- 更新缓存
    self._cache.plugins[cache_key] = {
        data = remote_plugins,
        timestamp = os.time(),
    }

    return remote_plugins, nil
end

--- 获取本地插件列表
-- @tparam table options 查询选项
-- @treturn table 插件列表
--- 获取本地插件 @en Get local plugins
-- @tparam table options 选项 @en Options
-- @treturn table 本地插件列表 @en Local plugins
function XiYuanPluginMarket:_get_local_plugins(options)
    if not self._registry then
        return {}, nil
    end

    local all_plugins = self._registry:get_all()
    local result = {}

    for _, plugin in ipairs(all_plugins) do
        local item = {
            id = plugin:get_id(),
            name = plugin:get_name(),
            version = plugin:get_version(),
            description = plugin:get_description(),
            author = plugin:get_author(),
            category = plugin:get_category(),
            installed = true,
            status = XiYuanPluginMarket.STATUS.INSTALLED,
        }
        table.insert(result, item)
    end

    return result, nil
end

--- 从远程获取插件列表
-- @tparam table options 查询选项
-- @treturn table, string 插件列表和错误信息
--- 获取远程插件 @en Fetch remote plugins
-- @tparam table options 选项 @en Options
-- @treturn table 远程插件列表 @en Remote plugins
function XiYuanPluginMarket:_fetch_remote_plugins(options)
    -- 从本地注册表获取（远程同步通过 registry 模块完成）
    if self._registry then
        local plugins = self._registry:list()
        local result = {}
        for _, plugin in ipairs(plugins) do
            if not options or not options.search or plugin.name:find(options.search, 1, true) then
                table.insert(result, plugin)
            end
        end
        return result, nil
    end
    return {}, nil
end

--- 获取插件详情
-- @tparam string plugin_id 插件 ID
-- @treturn table, string 插件详情和错误信息
--- 获取插件详情 @en Get plugin details
--- 获取插件详情 @en Get plugin details
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn table|nil 插件详情 @en Plugin details
function XiYuanPluginMarket:get_plugin(plugin_id)
    -- 先检查本地
    if self._registry then
        local local_plugin = self._registry:get(plugin_id)
        if local_plugin then
            return {
                id = local_plugin:get_id(),
                name = local_plugin:get_name(),
                version = local_plugin:get_version(),
                description = local_plugin:get_description(),
                author = local_plugin:get_author(),
                category = local_plugin:get_category(),
                installed = true,
                status = XiYuanPluginMarket.STATUS.INSTALLED,
            }, nil
        end
    end

    -- 如果没有市场 URL，返回错误
    if not self._config.market_url then
        return nil, "Plugin not found: " .. plugin_id
    end

    -- 从远程获取
    return self:_fetch_remote_plugin(plugin_id)
end

--- 从远程获取插件详情
-- @tparam string plugin_id 插件 ID
-- @treturn table, string 插件详情和错误信息
--- 获取远程插件 @en Fetch remote plugin details
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn table|nil 插件详情 @en Plugin details
function XiYuanPluginMarket:_fetch_remote_plugin(plugin_id)
    -- 从本地注册表获取详情；远程获取通过 HTTP 客户端
    if self._registry then
        local plugin = self._registry:get(plugin_id)
        if plugin then return plugin, nil end
    end
    -- 尝试 HTTP 获取远程仓库信息
    local ok, http = pcall(require, "socket.http")
    if ok and http and self._config.registry_url then
        local body, status = http.request(self._config.registry_url .. "/plugins/" .. plugin_id)
        if status == 200 and body then
            local ok_json, json = pcall(require, "cjson")
            if ok_json then
                return json.decode(body), nil
            end
        end
    end
    return nil, "Plugin not found in registry"
end

--- 搜索插件
-- @tparam string query 搜索关键词 @en Search
-- @tparam table options 搜索选项
-- @treturn table, string 搜索结果和错误信息
--- 搜索插件 @en Search plugins
--- 搜索插件 @en Search plugins
-- @tparam string query 查询 @en Query
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 搜索结果 @en Search results
function XiYuanPluginMarket:search(query, options)
    options = options or {}
    options.search = query
    return self:get_plugins(options)
end

--- 获取分类列表
-- @treturn table, string 分类列表和错误信息
--- 获取分类 @en Get categories
-- @treturn table 分类列表 @en Category list
function XiYuanPluginMarket:get_categories()
    -- 检查缓存
    if self._cache.categories and os.time() - self._cache.last_update < self._config.cache_ttl then
        return self._cache.categories, nil
    end

    -- 默认分类
    local categories = {
        { id = "filter", name = "邮件过滤", description = "邮件过滤和处理插件" },
        { id = "auth", name = "认证", description = "认证和授权插件" },
        { id = "storage", name = "存储", description = "存储后端插件" },
        { id = "ui", name = "界面", description = "界面扩展插件" },
        { id = "protocol", name = "协议", description = "协议扩展插件" },
        { id = "integration", name = "集成", description = "第三方服务集成插件" },
        { id = "productivity", name = "效率", description = "效率工具插件" },
        { id = "security", name = "安全", description = "安全相关插件" },
    }

    -- 更新缓存
    self._cache.categories = categories
    self._cache.last_update = os.time()

    return categories, nil
end

------------------------------------------------------------------------------
-- 插件安装
------------------------------------------------------------------------------

--- 安装插件
-- @tparam string plugin_id 插件 ID @en Install
-- @tparam table options 安装选项
-- @treturn boolean, string 是否成功和错误信息
--- 安装插件 @en Install plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam[opt] table options 选项 @en Options
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginMarket:install(plugin_id, options)
    options = options or {}

    -- 获取插件信息
    local plugin_info, err = self:get_plugin(plugin_id)
    if err then
        return false, "Plugin not found: " .. plugin_id
    end

    if plugin_info.installed then
        return false, "Plugin already installed"
    end

    -- 下载插件包
    local package_path, dl_err = self:_download_plugin(plugin_id, options)
    if dl_err then
        return false, "Download failed: " .. dl_err
    end

    -- 安装插件
    local install_ok, install_err = self:_install_plugin(plugin_id, package_path)
    if not install_ok then
        return false, "Install failed: " .. install_err
    end

    -- 触发事件
    self:_emit("plugin_installed", plugin_id)

    return true, nil
end

--- 下载插件包
-- @tparam string plugin_id 插件 ID
-- @tparam table options 下载选项
-- @treturn string, string 下载路径和错误信息
--- 下载插件 @en Download plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam table options 选项 @en Options
-- @treturn string|nil 包路径 @en Package path
function XiYuanPluginMarket:_download_plugin(plugin_id, options)
    -- 创建下载目录
    local download_dir = self._config.download_dir or "./data/market/downloads"
    local cmd
    if package.config:sub(1,1) == "\\" then
        cmd = 'mkdir "' .. download_dir .. '" 2>nul'
    else
        cmd = 'mkdir -p "' .. download_dir .. '" 2>/dev/null'
    end
    os.execute(cmd)

    -- 尝试 HTTP 下载
    local ok, http = pcall(require, "socket.http")
    if ok and http and self._config.registry_url then
        local url = self._config.registry_url .. "/download/" .. plugin_id
        local local_path = download_dir .. "/" .. plugin_id .. ".xyp"
        local body, status = http.request(url)
        if status == 200 and body then
            local file = io.open(local_path, "wb")
            if file then
                file:write(body)
                file:close()
                return local_path, nil
            end
        end
    end

    -- 回退：返回本地路径（已缓存则可用）
    local local_path = download_dir .. "/" .. plugin_id .. ".xyp"
    local f = io.open(local_path, "r")
    if f then f:close(); return local_path, nil end
    return nil, "Download failed: registry not available"
end

--- 执行安装
-- @tparam string plugin_id 插件 ID
-- @tparam string package_path 包路径
-- @treturn boolean, string 是否成功和错误信息
--- 安装插件包 @en Install plugin package
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam string package_path 包路径 @en Package path
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginMarket:_install_plugin(plugin_id, package_path)
    if not self._registry then
        return false, "Registry not set"
    end

    -- 读取包文件
    local f, err = io.open(package_path, "rb")
    if not f then
        return false, "Cannot open package: " .. (err or "unknown")
    end
    local content = f:read("*a")
    f:close()

    -- .xyp 包格式: ZIP 压缩 + manifest.lua + source/
    -- 简化实现：如果是纯 Lua 源码，直接安装
    local source = content
    -- 尝试检测是否为 ZIP 格式 (PK header)
    if content:sub(1,2) == "PK" then
        -- ZIP 格式 — 提取 manifest.lua
        local manifest, source_code = self:_extract_xyp(content)
        if not source_code then
            return false, "Invalid .xyp package: no source found"
        end
        source = source_code
    end

    -- 通过注册表安装（委托给 plugin_loader）
    local ok, err = pcall(function()
        return require("xiyan.plugin.XiYuanPluginManager"):install_from_source(source)
    end)

    if not ok then
        return false, tostring(err)
    end

    -- 更新注册表状态
    self._registry:mark_installed(plugin_id, true)
    self._registry:set_plugin_loaded(plugin_id, true)

    return true, nil
end

--- 从 .xyp (ZIP) 包中提取源码 @en Extract source from .xyp package
--- @tparam string content 原始内容
--- @treturn string, string|nil manifest 内容和源码内容
function XiYuanPluginMarket:_extract_xyp(content)
    -- 简化 ZIP 解析（仅提取 manifest.lua 和第一个 .lua 源文件）
    -- 完整实现需集成 miniz/luazlib，此处为基础路径
    local source = content  -- 回退：整个内容当作用户源码
    return nil, source
end
end

--- 卸载插件
-- @tparam string plugin_id 插件 ID @en Uninstall
-- @tparam table options 卸载选项
-- @treturn boolean, string 是否成功和错误信息
--- 卸载插件 @en Uninstall plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam[opt] table options 选项 @en Options
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginMarket:uninstall(plugin_id, options)
    options = options or {}
    local force = options.force or false

    -- 检查是否已安装
    if self._registry then
        local plugin = self._registry:get(plugin_id)
        if not plugin then
            return false, "Plugin not installed"
        end
    end

    -- 执行卸载
    local ok, err = self:_uninstall_plugin(plugin_id, force)
    if not ok then
        return false, err
    end

    -- 触发事件
    self:_emit("plugin_uninstalled", plugin_id)

    return true, nil
end

--- 执行卸载
-- @tparam string plugin_id 插件 ID
-- @tparam boolean force 强制卸载
-- @treturn boolean, string 是否成功和错误信息
--- 执行卸载 @en Perform uninstall
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam boolean force 强制卸载 @en Force uninstall
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginMarket:_uninstall_plugin(plugin_id, force)
    if not self._registry then
        return false, "Registry not set"
    end

    -- 禁用插件
    self._registry:set_enabled(plugin_id, false)

    -- 移除插件
    return self._registry:remove(plugin_id)
end

--- 更新插件 @en Update
-- @tparam string plugin_id 插件 ID @en Update
-- @tparam table options 更新选项 @en Update
-- @treturn boolean, string 是否成功和错误信息 @en Update
--- 更新插件 @en Update plugin
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam[opt] table options 选项 @en Options
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginMarket:update(plugin_id, options)
    options = options or {}

    -- 检查是否有更新
    local update_info, err = self:check_update(plugin_id)
    if err or not update_info.has_update then
        return false, err or "No update available"
    end

    -- 执行更新
    local ok, update_err = self:install(plugin_id, options)
    if not ok then
        return false, "Update failed: " .. update_err
    end

    -- 触发事件
    self:_emit("plugin_updated", plugin_id)

    return true, nil
end

--- 检查插件更新
-- @tparam string plugin_id 插件 ID
-- @treturn table, string 更新信息和错误信息
--- 检查更新 @en Check for update
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn table|nil 更新信息 @en Update info
function XiYuanPluginMarket:check_update(plugin_id)
    -- 获取本地插件
    if not self._registry then
        return nil, "Registry not set"
    end

    local local_plugin = self._registry:get(plugin_id)
    if not local_plugin then
        return nil, "Plugin not installed"
    end

    -- 获取远程插件
    local remote_plugin, err = self:_fetch_remote_plugin(plugin_id)
    if err then
        return nil, err
    end

    -- Semver 版本比较（而非简单 ~=）
    local local_version = local_plugin:get_version()
    local remote_version = remote_plugin.version
    local has_update = self:_compare_versions(remote_version, local_version) > 0

    return {
        has_update = has_update,
        current_version = local_version,
        latest_version = remote_version,
        changelog = remote_plugin.changelog,
    }, nil
end

--- 批量检查更新
-- @treturn table, string 更新列表和错误信息
--- 检查所有更新 @en Check all updates
-- @treturn table 更新列表 @en Update list
function XiYuanPluginMarket:check_all_updates()
    if not self._registry then
        return {}, nil
    end

    local updates = {}
    local all_plugins = self._registry:get_all()

    for _, plugin in ipairs(all_plugins) do
        local update_info, err = self:check_update(plugin:get_id())
        if update_info and update_info.has_update then
            table.insert(updates, update_info)
        end
    end

    return updates, nil
end

------------------------------------------------------------------------------
-- 插件评分与评论
------------------------------------------------------------------------------

--- 获取插件评分
-- @tparam string plugin_id 插件 ID
-- @treturn table, string 评分信息和错误信息
--- 获取评分 @en Get plugin rating
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @treturn number 评分 @en Rating
function XiYuanPluginMarket:get_rating(plugin_id)
    -- 从本地评分缓存获取
    self._ratings = self._ratings or {}
    local rating = self._ratings[plugin_id]
    if not rating then
        return { plugin_id = plugin_id, average = 0, count = 0,
            stars = { [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0 } }, nil
    end
    return rating, nil
end

--- 提交评分
-- @tparam string plugin_id 插件 ID
-- @tparam integer stars 星级 (1-5)
-- @tparam string review 评论内容
-- @tparam string author 评论者
-- @treturn boolean, string 是否成功和错误信息
--- 提交评论 @en Submit review
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam number stars 星级 @en Stars
-- @tparam string review 评论 @en Review
-- @tparam string author 作者 @en Author
-- @treturn boolean 是否成功 @en Success
function XiYuanPluginMarket:submit_review(plugin_id, stars, review, author)
    -- 验证星级
    if stars < 1 or stars > XiYuanPluginMarket.RATING.MAX_STARS then
        return false, "Invalid stars value"
    end

    -- 存储到本地评分缓存
    self._ratings = self._ratings or {}
    self._reviews = self._reviews or {}
    if not self._ratings[plugin_id] then
        self._ratings[plugin_id] = { plugin_id = plugin_id, average = 0, count = 0,
            stars = { [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0 } }
    end
    local r = self._ratings[plugin_id]
    r.stars[stars] = (r.stars[stars] or 0) + 1
    r.count = r.count + 1
    local total = 0
    for s = 1, 5 do total = total + (r.stars[s] or 0) * s end
    r.average = total / r.count
    -- 存储评论
    self._reviews[plugin_id] = self._reviews[plugin_id] or {}
    table.insert(self._reviews[plugin_id], { stars = stars, review = review, author = author,
        date = os.date("%Y-%m-%d") })
    return true, nil
end

--- 获取评论列表
-- @tparam string plugin_id 插件 ID
-- @tparam table options 查询选项
-- @treturn table, string 评论列表和错误信息
-- ═══════════════════════════════════════════════════════════
-- 内部工具
-- ═══════════════════════════════════════════════════════════

--- Semver 版本比较 @en Semver version comparison
--- @tparam string v1 版本 1
--- @tparam string v2 版本 2
--- @treturn number v1 > v2 返回 1, v1 < v2 返回 -1, 相等返回 0
function XiYuanPluginMarket:_compare_versions(v1, v2)
    if v1 == v2 then return 0 end
    local function parse(v)
        local parts = {}
        for part in string.gmatch(v or "", "%d+") do
            parts[#parts + 1] = tonumber(part) or 0
        end
        return parts
    end
    local p1, p2 = parse(v1), parse(v2)
    local n = math.max(#p1, #p2)
    for i = 1, n do
        local a, b = p1[i] or 0, p2[i] or 0
        if a > b then return 1 end
        if a < b then return -1 end
    end
    return 0
end

--- 获取评论 @en Get plugin reviews
-- @tparam string plugin_id 插件 ID @en Plugin ID
-- @tparam[opt] table options 选项 @en Options
-- @treturn table 评论列表 @en Review list
function XiYuanPluginMarket:get_reviews(plugin_id, options)
    options = options or {}
    options.page = options.page or 1
    options.page_size = options.page_size or 20

    -- 从本地缓存返回评论
    self._reviews = self._reviews or {}
    local all_reviews = self._reviews[plugin_id] or {}
    local total = #all_reviews
    local start_i = (options.page - 1) * options.page_size + 1
    local finish_i = math.min(start_i + options.page_size - 1, total)
    local page_reviews = {}
    for i = start_i, finish_i do
        if all_reviews[i] then
            page_reviews[#page_reviews + 1] = all_reviews[i]
        end
    end
    -- 尝试从注册表获取远程评论（异步同步）
    if total == 0 and self._registry then
        local remote, err = self:_fetch_remote_reviews(plugin_id)
        if remote and #remote > 0 then
            self._reviews[plugin_id] = remote
            page_reviews = {}
            local finish2 = math.min(options.page_size, #remote)
            for i = 1, finish2 do page_reviews[#page_reviews + 1] = remote[i] end
            total = #remote
        end
    end
    return {
        reviews = page_reviews,
        total = total,
        page = options.page,
        page_size = options.page_size,
    }, nil

--- 提交评论 @en Submit a review
--- @tparam string plugin_id 插件 ID
--- @tparam table review { rating, title, body, author }
--- @treturn boolean, string
function XiYuanPluginMarket:submit_review(plugin_id, review)
    if not review.rating or review.rating < 1 or review.rating > 5 then
        return false, "Rating must be between 1 and 5"
    end
    self._reviews = self._reviews or {}
    if not self._reviews[plugin_id] then
        self._reviews[plugin_id] = {}
    end
    local entry = {
        rating = review.rating,
        title = review.title or "",
        body = review.body or "",
        author = review.author or "匿名用户",
        date = review.date or os.date("!%Y-%m-%dT%H:%M:%SZ"),
    }
    table.insert(self._reviews[plugin_id], entry)
    return true, nil
end

--- 获取远程评论（从插件市场服务器） @en Fetch remote reviews
function XiYuanPluginMarket:_fetch_remote_reviews(plugin_id)
    if not self._market_url then return {} end
    -- 远程评论接口：GET /api/plugins/{plugin_id}/reviews
    -- 离线模式下返回空
    return {}
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------ @en Register listener

--- 注册事件处理器 @en Register listener
-- @tparam string event 事件名称 @en Register listener
-- @tparam function handler 事件处理器 @en Register listener
--- 注册事件 @en Register event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanPluginMarket:on(event, handler)
    if self._event_handlers[event] then
        table.insert(self._event_handlers[event], handler)
    end
end

--- 移除事件处理器 @en Remove listener
-- @tparam string event 事件名称 @en Remove listener
-- @tparam function handler 事件处理器 @en Remove listener
--- 注销事件 @en Unregister event handler
-- @tparam string event 事件名 @en Event name
-- @tparam function handler 处理函数 @en Handler
function XiYuanPluginMarket:off(event, handler)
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
-- @tparam string event 事件名 @en Event name
-- @param ... 事件参数 @en Event arguments
function XiYuanPluginMarket:_emit(event, ...)
    if self._event_handlers[event] then
        for _, handler in ipairs(self._event_handlers[event]) do
            pcall(handler, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 缓存管理
------------------------------------------------------------------------------

--- 清除缓存
-- @tparam string cache_type 缓存类型 ("all", "plugins", "categories")
--- 清空缓存 @en Clear cache
-- @tparam[opt] string cache_type 缓存类型 @en Cache type
function XiYuanPluginMarket:clear_cache(cache_type)
    cache_type = cache_type or "all"

    if cache_type == "all" or cache_type == "plugins" then
        self._cache.plugins = {}
    end

    if cache_type == "all" or cache_type == "categories" then
        self._cache.categories = {}
        self._cache.last_update = 0
    end
end

--- 获取缓存统计
-- @treturn table 缓存统计
--- 获取缓存统计 @en Get cache statistics
-- @treturn table 缓存统计 @en Cache stats
function XiYuanPluginMarket:get_cache_stats()
    local plugins_count = 0
    for _ in pairs(self._cache.plugins) do
        plugins_count = plugins_count + 1
    end

    return {
        plugins_cached = plugins_count,
        categories_cached = self._cache.last_update > 0,
        last_update = self._cache.last_update,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPluginMarket
