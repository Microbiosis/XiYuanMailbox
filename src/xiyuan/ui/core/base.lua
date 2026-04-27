--[[
    GUI Core Base Component
    GUI 核心基础组件
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    Prototype-based component system, inspired by LCUI and tekUI design
    基于原型模式的组件系统，借鉴 LCUI 和 tekUI 的设计思想
    New features: Declarative notification system, lifecycle hooks, module() factory function
    新增：声明式通知系统、生命周期钩子、module() 工厂函数
    @version 1.1.0  -- Lua 5.5 optimized
]]
local _M = {}
--[[
    唯一ID生成器
]]
local id_counter = 0
local function generate_id()
    id_counter = id_counter + 1
    return "widget_" .. id_counter
end
--============================================
-- 声明式通知系统 (借鉴 tekUI)
--============================================
local NOTIFY_ALWAYS = {}  -- 任何值变化都触发
local NOTIFY_SELF = function(a, n) return a[n] end  -- 插入对象自身
local NOTIFY_VALUE = function(a, n) return a[n] end  -- 插入触发值
--[[
    通知处理器
    @param target table 目标对象
    @param handler table {object, method, args...}
    @param args table 参数表
]]
local function execute_notify(_, handler, args)
    if not handler then return end

    local obj = handler[1]
    local method = handler[2]

    if type(method) == "function" then
        -- 直接调用函数
        return method(obj, table.unpack(args or {}))
    end

    -- Guard Clause: 非字符串方法或对象为空，直接返回
    if type(method) ~= "string" or not obj then return end

    -- 调用对象方法
    local fn = obj[method]
    if type(fn) == "function" then
        return fn(obj, table.unpack(args or {}))
    end
end
--[[
    构建通知参数表
    @param old_value any 旧值
    @param self table 自身
    @param value any 新值
    @param attr string 属性名
    @return table 参数表
]]
local function build_notify_args(old_value, value, attr)
    return {
        [-2] = old_value,  -- 旧值
        [-1] = nil,        -- 自身（避免循环引用）
        [0] = value,       -- 新值
        attr = attr        -- 属性名
    }
end
--[[
    执行一组通知处理器
    @param self table 组件实例
    @param handlers table 处理器列表
    @param args table 参数表
]]
local function execute_notify_handlers(self, handlers, args)
    if not handlers then return end
    for _, handler in ipairs(handlers) do
        execute_notify(self, handler, args)
    end
end
--[[
    执行通知链
    @param self table 通知持有者
    @param attr string 属性名
    @param value any 新值
    @param old_value any 旧值
    @param notify_type any 通知类型 (NOTIFY_ALWAYS 或具体值)
]]
local function do_notifications(self, attr, value, old_value,_)
    local notifs = self._notifications
    if not notifs then return end

    local attr_notifs = notifs[attr]
    if not attr_notifs then return end

    local args = build_notify_args(old_value, self, value, attr)

    -- 触发 NOTIFY_ALWAYS 通知
    execute_notify_handlers(self, attr_notifs[NOTIFY_ALWAYS], args)

    -- 触发特定值的通知
    execute_notify_handlers(self, attr_notifs[value], args)
end
--============================================
-- Widget 基类
--============================================
local Widget = {}
Widget.__index = Widget
Widget.__type = "Widget"
-- 默认原型 (可以被继承和扩展)
Widget._NAME = "Widget"
Widget._super = nil
--[[
    创建新的 Widget
    @param prototype table 原型对象（可选）
    @return Widget 新创建的组件实例
]]
function _M.new(prototype)
    local instance = setmetatable({}, { __index = prototype or Widget })

    -- 基本属性
    instance.id = generate_id()
    instance.type = "Widget"
    instance.name = ""
    instance.title = ""

    -- 父子关系
    instance.parent = nil
    instance.children = {}

    -- 尺寸和位置 (盒模型)
    instance.x = 0
    instance.y = 0
    instance.width = 100
    instance.height = 30

    -- 实际边界 (用于布局)
    instance.bounds = { x = 0, y = 0, width = 100, height = 30 }

    -- 内边距、边框、外边距
    instance.padding = { top = 0, right = 0, bottom = 0, left = 0 }
    instance.border = { top = 0, right = 0, bottom = 0, left = 0 }
    instance.margin = { top = 0, right = 0, bottom = 0, left = 0 }

    -- 样式
    instance.style = {}
    instance.properties = {}  -- 计算后的样式属性 (借鉴 tekUI)

    -- 状态标志
    instance.flags = {
        visible = true,
        enabled = true,
        focused = false,
        checked = false,
        hover = false,
        pressed = false,
        active = false,    -- 激活状态
        disabled = false,  -- 禁用状态
    }

    -- 用户数据
    instance.data = {}

    -- 脏标记（用于脏矩形渲染优化）
    instance.dirty = true
    instance.dirty_rect = nil

    -- 布局状态
    instance.needs_layout = true
    instance.layout_cache = nil
    instance.layout_spec = nil  -- 布局规格 (借鉴 lua-lwtk)

    -- 通知系统
    instance._notifications = {}

    -- 事件信号
    instance._signals = {}

    -- 生命周期状态
    instance._mounted = false
    instance._initialized = false

    return instance
end
--[[
    module() 工厂函数 - 更简洁的创建方式
    @param class_name string 类名
    @param prototype table 原型 (可选)
    @return function 创建实例的函数
]]
function _M.module(class_name, prototype)
    prototype = prototype or {}
    prototype._NAME = class_name
    prototype._super = nil

    local function create(opts)
        local instance = _M.new(prototype)

        -- 应用初始化选项
        if opts then
            for k, v in pairs(opts) do
                if k ~= "parent" then
                    instance[k] = v
                end
            end
        end

        -- 生命周期钩子
        if instance.onCreate then
            instance:onCreate(opts)
        end

        return instance
    end

    create.prototype = prototype
    create.className = class_name

    return create
end
--============================================
-- 声明式通知 (借鉴 tekUI)
--============================================
--[[
    添加类级别通知声明
    @param class table 类或原型
    @param attr string 属性名
    @param notify_type any 通知类型 (NOTIFY_ALWAYS 或具体值)
    @param handler table {object, method, args...}
]]
function Widget:addClassNotify(attr, notify_type, handler)
    self._notifications = self._notifications or {}
    self._notifications[attr] = self._notifications[attr] or {}
    self._notifications[attr][notify_type] = self._notifications[attr][notify_type] or {}
    table.insert(self._notifications[attr][notify_type], handler)
end
--[[
    添加实例通知
    @param attr string 属性名
    @param notify_type any 通知类型
    @param handler table 处理器
]]
function Widget:addNotify(attr, notify_type, handler)
    -- 实例级别通知会在 setValue 时检查
    self._instance_notifications = self._instance_notifications or {}
    self._instance_notifications[attr] = self._instance_notifications[attr] or {}
    self._instance_notifications[attr][notify_type] = self._instance_notifications[attr][notify_type] or {}
    table.insert(self._instance_notifications[attr][notify_type], handler)
end
--[[
    执行实例级别的通知
    @param inst_notifs table 实例通知表
    @param key string 属性名
    @param args table 参数表
]]
local function execute_instance_notifications(inst_notifs, key, args)
    local key_notifs = inst_notifs[key]
    if not key_notifs then return end

    -- 触发 ALWAYS 通知
    execute_notify_handlers(nil, key_notifs[NOTIFY_ALWAYS], args)

    -- 触发特定值通知
    local value = args[0]
    execute_notify_handlers(nil, key_notifs[value], args)
end
--[[
    setValue - 设置属性并触发通知
    @param key string 属性名
    @param value any 新值
    @param notify boolean 是否触发通知 (可选, 默认 true)
]]
function Widget:setValue(key, value, notify)
    -- Guard Clause: 默认触发通知
    if notify == false then
        self[key] = value
        return
    end

    local oldval = self[key]
    if value == nil then value = oldval end

    -- 构建通知参数
    local args = build_notify_args(oldval, self, value, key)

    -- 先触发类级别通知
    do_notifications(self, key, value, oldval, NOTIFY_ALWAYS)

    -- 再触发实例级别通知
    local inst_notifs = self._instance_notifications
    if inst_notifs then
        execute_instance_notifications(inst_notifs, key, args)
    end

    self[key] = value
end
--============================================
-- 生命周期钩子
--============================================
--[[
    onCreate - 创建时调用
]]
-- luacheck: ignore 212
function Widget:onCreate(_)
    -- 子类实现
    -- self 参数保留用于子类覆盖
end
--[[
    onInit - 初始化时调用 (组件添加到DOM后)
]]
function Widget:onInit()
    self._initialized = true
end
--[[
    onMount - 挂载时调用
]]
function Widget:onMount()
    self._mounted = true
    self:mark_dirty()
end
--[[
    onUnmount - 卸载时调用
]]
function Widget:onUnmount()
    self._mounted = false
end
--[[
    onDestroy - 销毁时调用
]]
function Widget:onDestroy()
    -- 清理子组件
    local children = self.children
    if children then
        for _, child in ipairs(children) do
            if child.onDestroy then
                child:onDestroy()
            end
        end
    end

    -- 断开父引用
    self.parent = nil
end
--============================================
-- 父子关系管理
--============================================
--[[
    添加子组件
    @param child Widget 子组件
    @param index number 插入位置（可选，默认末尾）
]]
function Widget:add_child(child, index)
    -- Guard Clause: 无效子组件检查
    if not child then return end

    -- 如果子组件已有父组件，先移除
    if child.parent then
        child.parent:remove_child(child)
    end

    child.parent = self

    if index then
        table.insert(self.children, index, child)
    else
        table.insert(self.children, child)
    end

    -- 生命周期
    if child.onMount then
        child:onMount()
    end

    -- 标记需要重新布局
    self:mark_layout_dirty()
    self:mark_dirty()
end
--[[
    移除子组件
    @param child Widget 子组件
]]
function Widget:remove_child(child)
    -- Guard Clause: 无效子组件检查
    if not child then return end

    for i, c in ipairs(self.children) do
        if c == child then
            table.remove(self.children, i)

            -- 生命周期
            if child.onUnmount then
                child:onUnmount()
            end

            child.parent = nil
            self:mark_layout_dirty()
            self:mark_dirty()
            return
        end
    end
end
--[[
    查找子组件
    @param id string 组件ID
    @return Widget|nil 找到的组件或nil
]]
function Widget:find_child_by_id(id)
    for _, child in ipairs(self.children) do
        if child.id == id then
            return child
        end
        local found = child:find_child_by_id(id)
        if found then return found end
    end
    return nil
end
--[[
    查找第一个匹配条件的子组件
    @param predicate function 谓词函数 (widget) -> boolean
    @return Widget|nil
]]
function Widget:find_child(predicate)
    for _, child in ipairs(self.children) do
        if predicate(child) then
            return child
        end
        local found = child:find_child(predicate)
        if found then return found end
    end
    return nil
end
--[[
    获取所有子组件
    @return table 子组件列表
]]
function Widget:get_children()
    return self.children
end
--[[
    获取子组件数量
    @return number 子组件数量
]]
function Widget:get_child_count()
    return #self.children
end
--============================================
-- 边界和布局
--============================================
--[[
    设置位置
    @param x number X坐标
    @param y number Y坐标
]]
function Widget:set_pos(x, y)
    -- Guard Clause: 无变化检查
    if self.x == x and self.y == y then return end

    self.x = x or self.x
    self.y = y or self.y
    self.bounds.x = self.x
    self.bounds.y = self.y
    self:mark_dirty()
end
--[[
    设置尺寸
    @param width number 宽度
    @param height number 高度
]]
function Widget:set_size(width, height)
    -- Guard Clause: 无变化检查
    if self.width == width and self.height == height then return end

    self.width = width or self.width
    self.height = height or self.height
    self.bounds.width = self.width
    self.bounds.height = self.height
    self:mark_dirty()
    self:mark_layout_dirty()
end
--[[
    设置位置和尺寸
    @param x number X坐标
    @param y number Y坐标
    @param width number 宽度
    @param height number 高度
]]
function Widget:set_bounds(x, y, width, height)
    self:set_pos(x, y)
    self:set_size(width, height)
end
--[[
    setFrame - 设置实际框架 (两阶段布局用)
    @param left number 左边界
    @param top number 上边界
    @param right number 右边界
    @param bottom number 下边界
]]
function Widget:setFrame(left, top, right, bottom)
    local old_x, old_y = self.x, self.y
    local old_w, old_h = self.width, self.height

    self.bounds = {
        x = left,
        y = top,
        width = right - left,
        height = bottom - top
    }

    self.x = left
    self.y = top
    self.width = right - left
    self.height = bottom - top

    -- 如果位置或尺寸变化，标记脏
    if old_x ~= self.x or old_y ~= self.y or old_w ~= self.width or old_h ~= self.height then
        self:mark_dirty()
    end
end
--[[
    获取绝对坐标（相对于根窗口）
    @return number, number 绝对X、Y坐标
]]
function Widget:get_absolute_pos()
    local x, y = self.x, self.y
    local p = self.parent
    while p do
        x = x + p.x
        y = y + p.y
        p = p.parent
    end
    return x, y
end
--============================================
-- 脏标记管理
--============================================
--[[
    标记组件为脏
]]
function Widget:mark_dirty()
    self.dirty = true
    self.dirty_rect = self.dirty_rect or {
        left = self.x,
        top = self.y,
        right = self.x + self.width,
        bottom = self.y + self.height
    }

    -- 向上传播脏标记
    if self.parent and self.parent.mark_dirty then
        self.parent:mark_dirty()
    end
end
--[[
    标记需要重新布局
]]
function Widget:mark_layout_dirty()
    self.needs_layout = true

    -- 向上传播布局标记
    if self.parent and self.parent.mark_layout_dirty then
        self.parent:mark_layout_dirty()
    end
end
--[[
    清除脏标记
]]
function Widget:clear_dirty()
    self.dirty = false
    self.dirty_rect = nil
end
--============================================
-- 信号系统 (事件增强)
--============================================
--[[
    创建监听器
    @param callback function 回调函数
    @param data any 用户数据
    @param once boolean 是否一次性监听
    @return table 监听器对象
]]
local function create_listener(callback, data, once)
    return {
        callback = callback,
        data = data,
        once = once
    }
end
--[[
    移除监听器
    @param signal table 信号列表
    @param listener table 要移除的监听器
]]
local function remove_listener(signal, listener)
    for i, l in ipairs(signal) do
        if l == listener then
            table.remove(signal, i)
            return true
        end
    end
    return false
end
--[[
    连接信号
    @param signal_name string 信号名
    @param callback function 回调函数
    @param data any 用户数据
    @return function 取消连接的函数
]]
function Widget:on(signal_name, callback, data)
    self._signals[signal_name] = self._signals[signal_name] or {}
    local signal = self._signals[signal_name]

    local listener = create_listener(callback, data, false)
    table.insert(signal, listener)

    -- 返回取消函数
    return function()
        remove_listener(signal, listener)
    end
end
--[[
    一次性监听
    @param signal_name string 信号名
    @param callback function 回调函数
    @param data any 用户数据
]]
function Widget:once(signal_name, callback, data)
    self._signals[signal_name] = self._signals[signal_name] or {}
    local signal = self._signals[signal_name]

    local listener = create_listener(callback, data, true)
    table.insert(signal, listener)
end
--[[
    发射信号
    @param signal_name string 信号名
    @param ... any 参数
    @return boolean 是否被阻止
]]
function Widget:emit(signal_name, ...)
    local signal = self._signals[signal_name]
    if not signal then return true end

    -- 复制列表避免在迭代中修改
    local to_remove = {}
    for i, listener in ipairs(signal) do
        local result = listener.callback(listener.data, ...)
        if result == false then
            return false  -- 阻止传播
        end
        if listener.once then
            table.insert(to_remove, i)
        end
    end

    -- 移除一次性监听器
    for i = #to_remove, 1, -1 do
        table.remove(signal, to_remove[i])
    end

    return true
end
--[[
    断开信号
    @param signal_name string 信号名
]]
function Widget:off(signal_name)
    if signal_name then
        self._signals[signal_name] = nil
    else
        self._signals = {}
    end
end
--============================================
-- 样式属性
--============================================
--[[
    获取计算后的样式属性
    @param name string 属性名
    @param default any 默认值
    @return any 属性值
]]
function Widget:get_style(name, default)
    return self.properties[name] or self.style[name] or default
end
--[[
    设置内联样式
    @param styles table 样式表
]]
function Widget:set_styles(styles)
    for k, v in pairs(styles) do
        self.style[k] = v
    end
    self:mark_dirty()
end
--============================================
-- 可见性和状态
--============================================
--[[
    显示组件
]]
function Widget:show()
    -- Guard Clause: 已显示检查
    if self.flags.visible then return end
    self.flags.visible = true
    self:emit("show")
    self:mark_dirty()
end
--[[
    隐藏组件
]]
function Widget:hide()
    -- Guard Clause: 已隐藏检查
    if not self.flags.visible then return end
    self.flags.visible = false
    self:emit("hide")
    self:mark_dirty()
end
--[[
    启用组件
]]
function Widget:enable()
    self.flags.enabled = true
    self.flags.disabled = false
    self:emit("enable")
end
--[[
    禁用组件
]]
function Widget:disable()
    self.flags.enabled = false
    self.flags.disabled = true
    self:emit("disable")
end
--[[
    获取焦点
]]
function Widget:focus()
    -- Guard Clause: 已有焦点检查
    if self.flags.focused then return end
    self.flags.focused = true
    self:emit("focus")
end
--[[
    失去焦点
]]
function Widget:blur()
    -- Guard Clause: 无焦点检查
    if not self.flags.focused then return end
    self.flags.focused = false
    self:emit("blur")
end
--============================================
-- 测量 (两阶段布局用)
--============================================
--[[
    measureSelf - 测量自身尺寸
    @param spec table 布局规格
    @return number, number 最小宽度, 最小高度
]]
function Widget:measureSelf(_)
    return self.width, self.height
end
--============================================
-- 导出
--============================================
_M.Widget = Widget
_M.NOTIFY_ALWAYS = NOTIFY_ALWAYS
_M.NOTIFY_SELF = NOTIFY_SELF
_M.NOTIFY_VALUE = NOTIFY_VALUE
return _M
