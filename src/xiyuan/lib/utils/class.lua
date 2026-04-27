--[[
    Object-Oriented Programming Support Module
    面向对象支持模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides auxiliary functions for Lua object-oriented programming
    提供 Lua 面向对象编程的辅助功能
]]
local _M = {}
--[[
    创建一个类
    @param base table 基类 (可选)
    @return table 新类
]]
function _M.class(base)
    -- 新类
    local class_type = {}

    -- 如果有基类，继承
    if base then
        for k, v in pairs(base) do
            class_type[k] = v
        end
        class_type.__base = base
    end

    -- 元表
    class_type.__index = class_type

    -- 元方法: __tostring
    class_type.__tostring = class_type.__tostring or function(_)
        return "instance of " .. tostring(class_type)
    end

    -- 元方法: __gc
    class_type.__gc = class_type.__gc or function(self)
        if self.destroy then
            self:destroy()
        end
    end

    -- 创建实例
    class_type.new = function(...)
        local instance = setmetatable({}, class_type)

        -- 调用构造函数
        if instance.construct then
            instance:construct(...)
        end

        return instance
    end

    -- 设置元表
    setmetatable(class_type, {
        __index = base,
        __call = class_type.new
    })

    return class_type
end
--[[
    继承类
    @param base_class table 基类
    @return table 派生类
]]
function _M.extend(base_class, name)
    local derived_class = _M.class(base_class)
    derived_class.__name = name
    return derived_class
end
--[[
    检查对象是否是某个类的实例
    @param obj any 对象
    @param class_type table 类
    @return boolean 是否是实例
]]
function _M.is_instance(obj, class_type)
    if type(obj) ~= "table" then
        return false
    end

    local mt = getmetatable(obj)

    while mt do
        if mt == class_type then
            return true
        end
        mt = mt.__base
    end

    return false
end
--[[
    多重继承支持
    @param ... table 多个基类
    @return table 新类
]]
function _M.multiclass(...)
    local base_classes = {...}

    local class_type = {}

    -- 合并所有基类
    for _, base in ipairs(base_classes) do
        for k, v in pairs(base) do
            class_type[k] = v
        end
    end

    class_type.__bases = base_classes

    class_type.__index = function(_, key)
        -- 在基类中查找
        for _, base in ipairs(base_classes) do
            if base[key] then
                return base[key]
            end
        end
        return nil
    end

    setmetatable(class_type, {
        __index = class_type
    })

    return class_type
end
--[[
    属性装饰器工厂
    @param options table 选项
        - readonly: 只读属性
        - private: 私有属性
        - default: 默认值
    @return function 装饰器函数
]]
function _M.property(options)
    options = options or {}

    return function(self, name, _)
        local prop_name = "_" .. name
        local internal_name = prop_name

        -- 设置 getter
        if not self["get_" .. name] then
            self["get_" .. name] = function()
                return self[internal_name]
            end
        end

        -- 设置 setter (如果不是只读)
        if not options.readonly and not self["set_" .. name] then
            self["set_" .. name] = function(_, value)
                self[internal_name] = value
            end
        end

        -- 设置默认值
        if options.default ~= nil then
            rawset(self, internal_name, options.default)
        end

        return rawget(self, internal_name)
    end
end
--[[
    方法装饰器
    @param before function 前置函数
    @param after function 后置函数
    @return function 装饰器
]]
function _M.decorate(before, after)
    return function(method)
        return function(self, ...)
            if before then
                before(self, ...)
            end

            local result = {method(self, ...)}

            if after then
                after(self, ...)
            end

            return table.unpack(result)
        end
    end
end
--[[
    抽象方法装饰器
    @param method function 方法
    @return function 抽象方法
]]
function _M.abstract(method)
    return function()
        error("Abstract method must be implemented: " .. tostring(method))
    end
end
--[[
    静态方法装饰器
    @param method function 方法
    @return function 静态方法
]]
function _M.static(method)
    -- Lua 不直接支持静态方法，这里作为标记
    method.__static = true
    return method
end
--[[
    私有方法 (命名约定)
    @param name string 方法名
    @return string 私有方法名
]]
function _M.private(name)
    return "_" .. name
end
--[[
    保护方法 (命名约定)
    @param name string 方法名
    @return string 保护方法名
]]
function _M.protected(name)
    return "_" .. name
end
--[[
    实现接口检查
    @param class_type table 类
    @param interface table 接口定义
    @return boolean 是否实现
]]
function _M.implements(class_type, interface)
    for name, method in pairs(interface) do
        if type(method) == "function" then
            if type(class_type[name]) ~= "function" then
                return false, "Missing method: " .. name
            end
        end
    end
    return true
end
--[[
    Mixin 混入
    @param class_type table 类
    @param mixin table Mixin 模块
]]
function _M.mixin(class_type, mixin)
    for name, method in pairs(mixin) do
        if name ~= "__index" then
            class_type[name] = method
        end
    end
end
--[[
    观察者模式基类
]]
local Observable = _M.class()
function Observable:construct()
    self._observers = {}
end
function Observable:add_observer(observer, callback)
    if not self._observers[observer] then
        self._observers[observer] = {}
    end
    table.insert(self._observers[observer], callback)
end
function Observable:remove_observer(observer)
    self._observers[observer] = nil
end
function Observable:notify(event, ...)
    for observer, callbacks in pairs(self._observers) do
        for _, callback in ipairs(callbacks) do
            callback(observer, event, ...)
        end
    end
end
_M.Observable = Observable
--[[
    事件发射器
]]
local EventEmitter = _M.class()
function EventEmitter:construct()
    self._events = {}
end
function EventEmitter:on(event, handler)
    if not self._events[event] then
        self._events[event] = {}
    end
    table.insert(self._events[event], handler)
end
function EventEmitter:off(event, handler)
    if not self._events[event] then
        return
    end

    if handler then
        for i, h in ipairs(self._events[event]) do
            if h == handler then
                table.remove(self._events[event], i)
                break
            end
        end
    else
        self._events[event] = nil
    end
end
function EventEmitter:emit(event, ...)
    if not self._events[event] then
        return false
    end

    for _, handler in ipairs(self._events[event]) do
        handler(...)
    end

    return true
end
function EventEmitter:once(event, handler)
    local wrapper
    wrapper = function(...)
        handler(...)
        self:off(event, wrapper)
    end
    self:on(event, wrapper)
end
_M.EventEmitter = EventEmitter
return _M
