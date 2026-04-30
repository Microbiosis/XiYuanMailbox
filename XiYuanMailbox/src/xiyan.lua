--[[
xiyan - XiYuan Mailbox 主入口

汐源邮箱 - 潮汐之源，连接无限

提供统一的模块加载接口和版本信息。
]]

------------------------------------------------------------------------------
-- 版本信息
------------------------------------------------------------------------------

local VERSION = {
    major = 3,
    minor = 0,
    patch = 0,
    string = "3.0.0",
    codename = "Moonlight",
    build = "20250101",
}

------------------------------------------------------------------------------
-- 模块缓存
------------------------------------------------------------------------------

local _modules = {}
local _initialized = false

------------------------------------------------------------------------------
-- 延迟加载函数
------------------------------------------------------------------------------

--- 创建延迟加载代理
-- @function _create_proxy
-- @local
-- @tparam string module_path 模块路径
-- @treturn table 代理对象
local function _create_proxy(module_path)
    return setmetatable({}, {
        __index = function(self, key)
            local m = require(module_path)
            return m[key]
        end,
        __call = function(self, ...)
            local m = require(module_path)
            return m(...)
        end,
    })
end

------------------------------------------------------------------------------
-- 子模块代理
------------------------------------------------------------------------------

--- 核心模块
local _core = _create_proxy("xiyan.core")

--- 协议模块
local _protocol = _create_proxy("xiyan.protocol")

--- 存储模块
local _storage = _create_proxy("xiyan.storage")

--- 加密模块
local _crypto = _create_proxy("xiyan.crypto")

--- 服务模块
local _service = _create_proxy("xiyan.service")

--- UI 模块
local _ui = _create_proxy("xiyan.ui")

--- 测试模块
local _test = _create_proxy("xiyan.test")

------------------------------------------------------------------------------
-- 核心 API
------------------------------------------------------------------------------

--- 初始化 xiyan 库
-- @function init
-- @tparam[opt] table options 初始化选项
-- @treturn boolean 是否成功
local function init(options)
    options = options or {}

    -- 初始化各模块
    if options.load_core ~= false then
        _core  -- 预加载核心
    end

    if options.load_protocol then
        _protocol
    end

    if options.load_storage then
        _storage
    end

    if options.load_crypto then
        _crypto
    end

    if options.load_service then
        _service
    end

    if options.load_ui then
        _ui
    end

    _initialized = true
    return true
end

--- 检查是否已初始化
-- @function is_initialized
-- @treturn boolean 是否已初始化
local function is_initialized()
    return _initialized
end

--- 获取版本信息
-- @function version
-- @treturn table 版本信息
local function version()
    return VERSION
end

--- 获取版本字符串
-- @function version_string
-- @treturn string 版本字符串
local function version_string()
    return VERSION.string
end

------------------------------------------------------------------------------
-- 加载器配置
------------------------------------------------------------------------------

--- 设置模块搜索路径
-- @function set_path
-- @tparam string path 搜索路径
local function set_path(path)
    package.path = path .. "/?.lua;" .. package.path
end

--- 添加模块搜索路径
-- @function add_path
-- @tparam string path 搜索路径
local function add_path(path)
    package.path = package.path .. ";" .. path .. "/?.lua"
end

------------------------------------------------------------------------------
-- 模块加载器
------------------------------------------------------------------------------

--- 加载模块 (延迟加载)
-- @function load
-- @tparam string name 模块名
-- @treturn any 模块
-- @treturn string|nil 错误信息
local function load(name)
    if _modules[name] then
        return _modules[name]
    end

    local module_name = "xiyan." .. name
    local ok, module = pcall(require, module_name)

    if not ok then
        return nil, module
    end

    _modules[name] = module
    return module
end

--- 预加载所有模块
-- @function preload
-- @treturn table 所有模块
local function preload()
    return {
        core = _core,
        protocol = _protocol,
        storage = _storage,
        crypto = _crypto,
        service = _service,
        ui = _ui,
        test = _test,
    }
end

------------------------------------------------------------------------------
-- 快捷访问
------------------------------------------------------------------------------

--- 快速创建主应用
-- @function create_app
-- @tparam[opt] string mode 运行模式 ("gui", "tui", "cli")
-- @tparam[opt] table options 配置选项
-- @treturn XiYuanApp 主应用实例
local function create_app(mode, options)
    local XiYuanApp = require("xiyan")
    return XiYuanApp.new(mode, options)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    -- 版本
    version = version,
    version_string = version_string,
    VERSION = VERSION,

    -- 初始化
    init = init,
    is_initialized = is_initialized,

    -- 路径
    set_path = set_path,
    add_path = add_path,

    -- 加载器
    load = load,
    preload = preload,

    -- 快捷
    create_app = create_app,

    -- 子模块 (延迟加载)
    core = _core,
    protocol = _protocol,
    storage = _storage,
    crypto = _crypto,
    service = _service,
    ui = _ui,
    test = _test,
}
