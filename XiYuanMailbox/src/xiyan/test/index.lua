--[[
XiYuan Test Layer - 测试层模块索引

汐源邮箱 - 潮汐之源，连接无限

导出所有测试层模块。
]]

------------------------------------------------------------------------------
-- 延迟加载测试层模块
------------------------------------------------------------------------------

local _test_modules = {
    Test = "xiyan.test.XiYuanTest",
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

    local module_name = _test_modules[name]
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

--- 获取所有模块名
-- @function list
-- @return table 模块名列表
local function list()
    local result = {}
    for name in pairs(_test_modules) do
        table.insert(result, name)
    end
    return result
end

------------------------------------------------------------------------------
-- 测试层接口
------------------------------------------------------------------------------

return {
    -- 模块加载
    load = load,
    list = list,

    -- 测试模块
    Test = setmetatable({}, {
        __call = function()
            return load("Test")
        end,
    }),
}
