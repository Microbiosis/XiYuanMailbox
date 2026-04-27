--[[
    GUI Mixin System
    GUI Mixin 系统
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Inspired by lua-lwtk's Mixin pattern
    Supports multiple inheritance, method overriding, lifecycle hooks
    借鉴 lua-lwtk 的 Mixin 模式
    支持多重继承、方法覆盖、生命周期钩子
]]
local _M = {}
--============================================
-- Mixin 基类
--============================================
local Mixin = {}
Mixin.__index = Mixin
Mixin.__mixins = {}
--[[
    创建 Mixin
    @param name string Mixin名称
    @param definition table Mixin定义
    @return Mixin
]]
function _M.new(name, definition)
    local mixin = setmetatable({
        name = name,
        _methods = {},
        _properties = {},
        _dependencies = {},  -- 依赖的其他Mixin
        _hooks = {},        -- 生命周期钩子
    }, Mixin)

    -- 注册方法和属性
    for k, v in pairs(definition) do
        if type(v) == "function" then
            mixin._methods[k] = v
        else
            mixin._properties[k] = v
        end
    end

    return mixin
end
--[[
    添加 Mixin 依赖
    @param dependency string 依赖的Mixin名称
]]
function Mixin:addDependency(dependency)
    table.insert(self._dependencies, dependency)
end
--============================================
-- Mixin 应用
--============================================
--[[
    将 Mixin 混入类
    @param class table 类或原型
    @param mixin Mixin Mixin实例
    @param options table 选项 {override, alias}
]]
function _M.include(class, mixin, options)
    options = options or {}

    -- 检查依赖
    _M.checkDependencies(class, mixin)

    -- 复制方法
    for name, method in pairs(mixin._methods) do
        local targetName = options.alias and (options.alias .. name) or name

        if options.override or class[targetName] == nil then
            class[targetName] = method
        end
    end

    -- 复制属性默认值
    for name, value in pairs(mixin._properties) do
        if class._defaultProperties then
            if class._defaultProperties[name] == nil then
                class._defaultProperties[name] = value
            end
        end
    end

    -- 注册到类的 mixins 列表
    class.__mixins = class.__mixins or {}
    class.__mixins[mixin.name] = mixin

    return class
end
--[[
    检查并加载依赖
    @param class table 类
    @param mixin Mixin Mixin
]]
function _M.checkDependencies(class, mixin)
    for _, dep in ipairs(mixin._dependencies) do
        if not class.__mixins or not class.__mixins[dep] then
            error(string.format("Mixin '%s' requires '%s' to be mixed in first", mixin.name, dep))
        end
    end
end
--============================================
-- 预定义 Mixin
--============================================
--[[
    Animatable - 可动画化混入
]]
_M.Animatable = _M.new("Animatable", {
    -- 启动动画
    startAnimation = function(self, animation)
        self._animations = self._animations or {}
        animation.target = self
        table.insert(self._animations, animation)

        if animation.onStart then
            animation:onStart()
        end

        return animation
    end,

    -- 停止动画
    stopAnimation = function(self, animation)
        if not self._animations then return end

        for i, anim in ipairs(self._animations) do
            if anim == animation or (animation and anim.name == animation) then
                if anim.onEnd then
                    anim:onEnd()
                end
                table.remove(self._animations, i)
            end
        end
    end,

    -- 停止所有动画
    stopAllAnimations = function(self)
        if not self._animations then return end

        for _, anim in ipairs(self._animations) do
            if anim.onEnd then
                anim:onEnd()
            end
        end
        self._animations = {}
    end,

    -- 更新动画
    updateAnimations = function(self, dt)
        if not self._animations then return end

        local completed = {}
        for i, anim in ipairs(self._animations) do
            anim.elapsed = (anim.elapsed or 0) + dt
            local progress = anim.elapsed / anim.duration

            if progress >= 1 then
                table.insert(completed, i)
                anim.progress = 1
                if anim.onUpdate then
                    anim:onUpdate(1)
                end
                if anim.onComplete then
                    anim:onComplete()
                end
            else
                anim.progress = progress
                if anim.onUpdate then
                    anim:onUpdate(progress)
                end
            end
        end

        -- 移除完成的动画
        for i = #completed, 1, -1 do
            table.remove(self._animations, completed[i])
        end
    end,

    -- 是否有运行中的动画
    hasAnimations = function(self)
        return self._animations and #self._animations > 0
    end,
})
--[[
    Draggable - 可拖拽混入
]]
_M.Draggable = _M.new("Draggable", {
    -- 开始拖拽
    startDrag = function(self, event)
        self._dragData = {
            startX = event.pos.x,
            startY = event.pos.y,
            offsetX = self.x - event.pos.x,
            offsetY = self.y - event.pos.y,
        }
        self.flags.dragging = true

        if self.onDragStart then
            self:onDragStart(self._dragData)
        end
    end,

    -- 更新拖拽
    updateDrag = function(self, event)
        if not self.flags.dragging or not self._dragData then return end

        self.x = event.pos.x + self._dragData.offsetX
        self.y = event.pos.y + self._dragData.offsetY

        if self.onDrag then
            self:onDrag(self._dragData, event)
        end
    end,

    -- 结束拖拽
    endDrag = function(self, event)
        if not self._dragData then return end

        if self.onDragEnd then
            self:onDragEnd(self._dragData, event)
        end

        self._dragData = nil
        self.flags.dragging = false
    end,
})
--[[
    Scrollable - 可滚动混入
]]
_M.Scrollable = _M.new("Scrollable", {
    -- 默认配置
    _properties = {
        scrollX = 0,
        scrollY = 0,
        scrollWidth = 0,
        scrollHeight = 0,
        scrollSpeed = 30,
    },

    -- 滚动到位置
    scrollTo = function(self, x, y)
        self.scrollX = math.max(0, math.min(x, self.scrollWidth - self.width))
        self.scrollY = math.max(0, math.min(y, self.scrollHeight - self.height))
        self:mark_dirty()
    end,

    -- 滚动到顶部
    scrollToTop = function(self)
        self:scrollTo(self.scrollX, 0)
    end,

    -- 滚动到底部
    scrollToBottom = function(self)
        self:scrollTo(self.scrollX, self.scrollHeight)
    end,

    -- 按增量滚动
    scrollBy = function(self, dx, dy)
        self:scrollTo(self.scrollX + dx, self.scrollY + dy)
    end,

    -- 获取滚动范围
    getScrollRange = function(self)
        return {
            maxX = math.max(0, self.scrollWidth - self.width),
            maxY = math.max(0, self.scrollHeight - self.height),
        }
    end,
})
--[[
    Resizable - 可调整大小混入
]]
_M.Resizable = _M.new("Resizable", {
    -- 默认配置
    _properties = {
        minWidth = 50,
        minHeight = 30,
        maxWidth = math.huge,
        maxHeight = math.huge,
        resizeHandle = 8,  -- 调整大小手柄大小
    },

    -- 开始调整大小
    startResize = function(self, direction, event)
        self._resizeData = {
            direction = direction,
            startX = event.pos.x,
            startY = event.pos.y,
            startWidth = self.width,
            startHeight = self.height,
            startPosX = self.x,
            startPosY = self.y,
        }
        self.flags.resizing = true

        if self.onResizeStart then
            self:onResizeStart(self._resizeData)
        end
    end,

    -- 更新调整大小
    updateResize = function(self, event)
        if not self.flags.resizing or not self._resizeData then return end

        local data = self._resizeData
        local dx = event.pos.x - data.startX
        local dy = event.pos.y - data.startY

        local newWidth = data.startWidth
        local newHeight = data.startHeight
        local newX = data.startPosX
        local newY = data.startPosY

        -- 根据方向调整
        if data.direction:find("e") then
            newWidth = data.startWidth + dx
        end
        if data.direction:find("s") then
            newHeight = data.startHeight + dy
        end
        if data.direction:find("w") then
            newWidth = data.startWidth - dx
            newX = data.startPosX + dx
        end
        if data.direction:find("n") then
            newHeight = data.startHeight - dy
            newY = data.startPosY + dy
        end

        -- 限制大小
        newWidth = math.max(self.minWidth, math.min(newWidth, self.maxWidth))
        newHeight = math.max(self.minHeight, math.min(newHeight, self.maxHeight))

        self.width = newWidth
        self.height = newHeight

        if data.direction:find("w") or data.direction:find("n") then
            self.x = newX
            self.y = newY
        end

        self:mark_dirty()

        if self.onResize then
            self:onResize(data.direction, newWidth, newHeight)
        end
    end,

    -- 结束调整大小
    endResize = function(self)
        if not self._resizeData then return end

        if self.onResizeEnd then
            self:onResizeEnd(self._resizeData)
        end

        self._resizeData = nil
        self.flags.resizing = false
    end,
})
--============================================
-- 工厂函数
--============================================
--[[
    创建带 Mixin 的类
    @param className string 类名
    @param baseClass table 基类
    @param mixins table Mixin列表
    @param definition table 类定义
    @return table 类
]]
function _M.createClass(className, baseClass, mixins, definition)
    -- 创建类
    local class = setmetatable({}, { __index = baseClass or {} })
    class._NAME = className
    class._super = baseClass
    class._defaultProperties = {}

    -- 应用 Mixin
    if mixins then
        for _, mixin in ipairs(mixins) do
            _M.include(class, mixin)
        end
    end

    -- 合并定义
    if definition then
        for k, v in pairs(definition) do
            class[k] = v
        end
    end

    -- 构造函数
    class.new = function(self, ...)
        local instance = setmetatable({}, { __index = self })

        -- 应用默认属性
        if self._defaultProperties then
            for k, v in pairs(self._defaultProperties) do
                instance[k] = v
            end
        end

        -- 调用初始化
        if instance.init then
            instance:init(...)
        end

        return instance
    end

    return class
end
return _M
