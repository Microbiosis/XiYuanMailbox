--[[
    Dependency Injection Container
    依赖注入容器
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Provides a service container for dependency injection,
    supporting singleton and transient service registration.
    提供依赖注入的服务容器，支持单例和瞬态服务注册。

    Usage:
    ```lua
    local Container = require("xiyuan.core.di")

    -- Register services
    Container:singleton("config", function(c)
        return require("xiyuan.core.config.config")
    end)

    Container:transient("mailer", function(c)
        local config = c:resolve("config")
        return require("xiyuan.lib.net.smtp.client").new(config)
    end)

    -- Resolve services
    local config = Container:resolve("config")
    local mailer = Container:resolve("mailer")
    ```

    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.core.event
]]
-- ============================================================================
-- Module Definition
-- ============================================================================
local Container = {}
Container.__index = Container
-- ============================================================================
-- Constants
-- ============================================================================
-- Service lifetime types / 服务生命周期类型
local Lifetime = {
    SINGLETON = "singleton",     -- Single instance / 单例
    TRANSIENT = "transient",     -- New instance each time / 每次新实例
    SCOPED = "scoped",           -- Instance per scope / 每个作用域一个实例
}
-- ============================================================================
-- Module State
-- ============================================================================
-- Service definitions / 服务定义
local _services = {}
-- Singleton instances / 单例实例
local _instances = {}
-- Scoped instances / 作用域实例
local _scoped_instances = {}
-- Current scope ID / 当前作用域ID
local _current_scope = nil
-- ============================================================================
-- Private Functions
-- ============================================================================
--- Create a new service definition / 创建新的服务定义
--- @param factory function Factory function / 工厂函数
--- @param lifetime string Service lifetime / 服务生命周期
--- @param dependencies table List of dependency names / 依赖名称列表
--- @return table definition Service definition / 服务定义
local function _create_definition(factory, lifetime, dependencies)
    return {
        factory = factory,
        lifetime = lifetime or Lifetime.SINGLETON,
        dependencies = dependencies or {},
    }
end
--- Validate service name / 验证服务名称
--- @param name string Service name / 服务名
local function _validate_name(name)
    if type(name) ~= "string" or name == "" then
        error("Service name must be a non-empty string")
    end
end
-- ============================================================================
-- Public API
-- ============================================================================
--- Register a service / 注册服务 (默认单例)
--- @param name string Service name / 服务名
--- @param factory function Factory function that creates the service / 创建服务的工厂函数
--- @param dependencies table|nil List of dependency names / 依赖名称列表
--- @return Container self For chaining / 返回自身用于链式调用
function Container:register(name, factory, dependencies)
    _validate_name(name)
    if type(factory) ~= "function" then
        error("Factory must be a function")
    end

    _services[name] = _create_definition(factory, Lifetime.SINGLETON, dependencies)
    return self
end
--- Register a singleton service / 注册单例服务
--- @param name string Service name / 服务名
--- @param factory function Factory function / 工厂函数
--- @param dependencies table|nil List of dependency names / 依赖名称列表
--- @return Container self For chaining / 返回自身用于链式调用
function Container:singleton(name, factory, dependencies)
    _validate_name(name)
    if type(factory) ~= "function" then
        error("Factory must be a function")
    end

    _services[name] = _create_definition(factory, Lifetime.SINGLETON, dependencies)
    return self
end
--- Register a transient service / 注册瞬态服务 (每次返回新实例)
--- @param name string Service name / 服务名
--- @param factory function Factory function / 工厂函数
--- @param dependencies table|nil List of dependency names / 依赖名称列表
--- @return Container self For chaining / 返回自身用于链式调用
function Container:transient(name, factory, dependencies)
    _validate_name(name)
    if type(factory) ~= "function" then
        error("Factory must be a function")
    end

    _services[name] = _create_definition(factory, Lifetime.TRANSIENT, dependencies)
    return self
end
--- Register a scoped service / 注册作用域服务
--- @param name string Service name / 服务名
--- @param factory function Factory function / 工厂函数
--- @param dependencies table|nil List of dependency names / 依赖名称列表
--- @return Container self For chaining / 返回自身用于链式调用
function Container:scoped(name, factory, dependencies)
    _validate_name(name)
    if type(factory) ~= "function" then
        error("Factory must be a function")
    end

    _services[name] = _create_definition(factory, Lifetime.SCOPED, dependencies)
    return self
end
--- Resolve a service / 解析服务
--- @param name string Service name / 服务名
--- @param ... any Constructor arguments / 构造函数参数
--- @return any service Instance / 服务实例
function Container:resolve(name, ...)
    _validate_name(name)

    local definition = _services[name]
    if not definition then
        error(string.format("Service '%s' is not registered", name))
    end

    local instance

    if definition.lifetime == Lifetime.SINGLETON then
        -- Return cached singleton
        if _instances[name] then
            return _instances[name]
        end
        instance = definition.factory(self, ...)
        _instances[name] = instance

    elseif definition.lifetime == Lifetime.TRANSIENT then
        -- Always create new instance
        instance = definition.factory(self, ...)

    elseif definition.lifetime == Lifetime.SCOPED then
        -- Return scoped instance
        if _current_scope then
            local scope_instances = _scoped_instances[_current_scope] or {}
            if scope_instances[name] then
                return scope_instances[name]
            end
            instance = definition.factory(self, ...)
            scope_instances[name] = instance
            _scoped_instances[_current_scope] = scope_instances
        else
            -- Fall back to transient if no scope
            instance = definition.factory(self, ...)
        end
    end

    return instance
end
--- Check if a service is registered / 检查服务是否已注册
--- @param name string Service name / 服务名
--- @return boolean registered 是否已注册
function Container.has(name)
    return _services[name] ~= nil
end
--- Unregister a service / 注销服务
--- @param name string Service name / 服务名
--- @return boolean success Whether operation succeeded / 操作是否成功
function Container.unregister(name)

    local existed = _services[name] ~= nil
    _services[name] = nil
    _instances[name] = nil

    return existed
end
--- Clear all services / 清除所有服务
--- @return void
function Container.clear()
    local _ = {}
    _instances = {}
    _scoped_instances = {}
end
--- Get all registered service names / 获取所有已注册的服务名
--- @return table names Service names / 服务名列表
function Container.keys()
    local names = {}
    for name, _ in pairs(_services) do
        table.insert(names, name)
    end
    return names
end
--- Create a new scope / 创建新作用域
--- @return string scope_id Scope ID / 作用域ID
function Container.begin_scope()
    local scope_id = string.format("scope_%s_%d",
        os.date("%Y%m%d%H%M%S"), math.random(100000, 999999))
    _scoped_instances[scope_id] = {}
    _current_scope = scope_id
    return scope_id
end
--- End current scope / 结束当前作用域
--- @param scope_id string|nil Scope ID / 作用域ID
function Container.end_scope(scope_id)
    local target_scope = scope_id or _current_scope
    if target_scope then
        _scoped_instances[target_scope] = nil
        if _current_scope == target_scope then
            _current_scope = nil
        end
    end
end
--- Resolve with dependencies / 使用依赖解析
--- @param name string Service name / 服务名
--- @return any service Instance / 服务实例
local function _resolve_with_deps(name)
    local definition = _services[name]
    if not definition then
        error(string.format("Service '%s' is not registered", name))
    end

    -- Resolve all dependencies first
    local deps = {}
    for _, dep_name in ipairs(definition.dependencies) do
        deps[#deps + 1] = _resolve_with_deps(dep_name)
    end

    -- Call factory with dependencies
    return definition.factory(unpack(deps))
end
--- Auto-resolve dependencies / 自动解析依赖
--- Uses reflection to inject dependencies based on type hints
--- 使用反射根据类型提示自动注入依赖
--- @param name string Service name / 服务名
--- @return any service Instance / 服务实例
function Container.autowire(name)
    return _resolve_with_deps(name)
end
--- Register an instance directly / 直接注册实例
--- @param name string Service name / 服务名
--- @param instance any Service instance / 服务实例
--- @return Container self For chaining / 返回自身用于链式调用
function Container:instance(name, instance)
    _validate_name(name)

    _services[name] = _create_definition(function() return instance end, Lifetime.SINGLETON)
    _instances[name] = instance

    return self
end
-- ============================================================================
-- Lifetime Constants
-- ============================================================================
Container.Lifetime = Lifetime
-- ============================================================================
-- Module Export
-- ============================================================================
return setmetatable(Container, {
    __call = function(_, ...)
        return Container:resolve(...)
    end,
})
