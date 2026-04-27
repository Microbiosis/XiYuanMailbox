--[[
    GUI List Widget
    GUI 列表控件

    List widget with virtual scrolling support, inspired by AWTK performance optimization
    支持虚拟滚动的列表控件，借鉴 AWTK 性能优化
    New features: Virtual scrolling optimization, column configuration, event enhancements
    新增：虚拟滚动优化、列配置、事件增强
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
local Mixin = require("xiyuan.lib.utils.mixin")
-- 引入 Mixin
local Scrollable = Mixin.Scrollable
--[[
    创建列表
    @param options table 配置选项
    @return List
]]
function _M.new(options)
    options = options or {}

    local list = Base.new()
    setmetatable(list, { __index = _M.List })

    -- 应用 Mixin
    Mixin.include(list, Scrollable)

    -- 基本属性
    list.type = "List"
    list.width = options.width or 40
    list.height = options.height or 20

    -- 列表项数据
    list.items = options.items or {}
    list.itemHeight = options.itemHeight or 3
    list.itemCount = 0

    -- 虚拟滚动配置
    list.virtualScroll = options.virtualScroll ~= false  -- 默认启用虚拟滚动
    list.scrollY = 0
    list.visibleStartIndex = 0
    list.visibleEndIndex = 0
    list.visibleCount = 0

    -- 选择
    list.selectedIndex = -1
    list.multiSelect = options.multiSelect or false
    list.selectedItems = {}

    -- 颜色配置
    list.colors = {
        bg = options.bgColor or Style.color(25, 25, 25),
        fg = options.fgColor or Style.color(255, 255, 255),
        itemBg = Style.color(30, 30, 30),
        itemHover = Style.color(40, 40, 40),
        itemSelected = Style.color(0, 80, 150),
        itemSelectedText = Style.color(255, 255, 255),
        border = Style.color(80, 80, 80),
        scrollbar = Style.color(100, 100, 100),
        scrollbarThumb = Style.color(150, 150, 150),
        headerBg = Style.color(40, 40, 40),
        headerFg = Style.color(200, 200, 200),
    }

    -- 状态
    list.flags = {
        visible = true,
        enabled = true,
        focused = false,
    }

    -- 滚动条
    list.showScrollbar = options.showScrollbar ~= false
    list.scrollbarWidth = 2

    -- 显示列配置
    list.columns = options.columns or {
        { title = "", width = 5 },  -- 选择框
        { title = "发件人", width = 15 },
        { title = "主题", width = 30 },
        { title = "时间", width = 15 },
    }

    -- 计算总宽度
    list.totalColumnWidth = 0
    for _, col in ipairs(list.columns) do
        list.totalColumnWidth = list.totalColumnWidth + col.width
    end

    -- 鼠标悬停项
    list.hoverIndex = -1

    -- 滚动高度计算
    list.scrollHeight = 0

    -- 启用事件
    Event.enable_events(list)

    -- 绑定事件
    list:_bindEvents()

    -- 计算列表项数量
    list:_updateItemCount()

    return list
end
--[[
    List 元表
]]
_M.List = setmetatable({}, { __index = Base.Widget })
--============================================
-- 事件绑定
--============================================
function _M.List:_bindEvents()
    -- 点击事件
    Event.on(self, Event.EventType.CLICK, function(event)
        local item = self:getItemAtPosition(event.pos.y)
        if item then
            self:_handleItemClick(item.index, item.data, event)
        end
    end)

    -- 悬停事件
    Event.on(self, Event.EventType.MOVE, function(event)
        local item = self:getItemAtPosition(event.pos.y)
        local newHoverIndex = item and item.index or -1

        if newHoverIndex ~= self.hoverIndex then
            local oldHoverIndex = self.hoverIndex
            self.hoverIndex = newHoverIndex

            -- 只重绘悬停变化的项
            local oldInRange = oldHoverIndex >= 0 and oldHoverIndex >= self.visibleStartIndex
                             and oldHoverIndex <= self.visibleEndIndex
            local newInRange = newHoverIndex >= 0 and newHoverIndex >= self.visibleStartIndex
                             and newHoverIndex <= self.visibleEndIndex
            if oldInRange then
                self:_markItemDirty(oldHoverIndex)
            end
            if newInRange then
                self:_markItemDirty(newHoverIndex)
            end
        end
    end)

    -- 滚动事件
    Event.on(self, Event.EventType.SCROLL, function(event)
        self:scrollBy(0, event.deltaY or 1)
    end)
end
--============================================
-- 列表项管理
--============================================
--[[
    更新列表项数量
]]
function _M.List:_updateItemCount()
    self.itemCount = #self.items
    self.scrollHeight = self.itemCount * self.itemHeight
    self:_updateVisibleRange()
end
--[[
    更新可见范围（虚拟滚动核心）
]]
function _M.List:_updateVisibleRange()
    -- 计算内容区域
    local contentHeight = self.height
    if self.showScrollbar then
        contentHeight = contentHeight - self.scrollbarWidth
    end

    -- 计算可见项范围
    self.visibleStartIndex = math.max(1, (self.scrollY // self.itemHeight) + 1)
    self.visibleCount = math.ceil(contentHeight / self.itemHeight) + 1  -- 多渲染一项用于平滑
    self.visibleEndIndex = math.min(self.itemCount, self.visibleStartIndex + self.visibleCount - 1)

    -- 限制滚动范围
    local maxScrollY = math.max(0, self.scrollHeight - contentHeight)
    self.scrollY = math.max(0, math.min(self.scrollY, maxScrollY))
end
--[[
    获取项数量
    @return number
]]
function _M.List:getItemCount()
    return self.itemCount
end
--[[
    添加项
    @param item table|string 项数据
]]
function _M.List:addItem(item)
    if type(item) == "string" then
        item = { text = item }
    end
    table.insert(self.items, item)
    self:_updateItemCount()
end
--[[
    插入项
    @param index number 位置
    @param item table|string 项数据
]]
function _M.List:insertItem(index, item)
    if type(item) == "string" then
        item = { text = item }
    end
    table.insert(self.items, index, item)
    self:_updateItemCount()
end
--[[
    删除项
    @param index number 位置
]]
function _M.List:removeItem(index)
    if index < 1 or index > self.itemCount then return end
    table.remove(self.items, index)

    -- 调整选择
    if self.selectedIndex == index then
        self.selectedIndex = -1
    elseif self.selectedIndex > index then
        self.selectedIndex = self.selectedIndex - 1
    end

    self:_updateItemCount()
end
--[[
    清空列表
]]
function _M.List:clear()
    self.items = {}
    self.selectedIndex = -1
    self.selectedItems = {}
    self.scrollY = 0
    self:_updateItemCount()
end
--[[
    设置数据源
    @param items table 数据列表
]]
function _M.List:setItems(items)
    self.items = items or {}
    self.selectedIndex = -1
    self.selectedItems = {}
    self.scrollY = 0
    self:_updateItemCount()
end
--[[
    获取数据源
    @return table 数据列表
]]
function _M.List:getItems()
    return self.items
end
--[[
    获取项
    @param index number 索引 (1-based)
    @return table|nil
]]
function _M.List:getItem(index)
    if index < 1 or index > self.itemCount then return nil end
    return self.items[index]
end
--[[
    更新项
    @param index number 索引
    @param item table 项数据
]]
function _M.List:updateItem(index, item)
    if index < 1 or index > self.itemCount then return end
    self.items[index] = item
    self:_markItemDirty(index)
end
--============================================
-- 选择管理
--============================================
--[[
    获取选择索引
    @return number
]]
function _M.List:getSelectedIndex()
    return self.selectedIndex
end
--[[
    获取选择的项
    @return table|nil
]]
function _M.List:getSelectedItem()
    if self.selectedIndex < 1 or self.selectedIndex > self.itemCount then
        return nil
    end
    return self.items[self.selectedIndex]
end
--[[
    选择项
    @param index number 索引
    @param force boolean 是否强制触发事件
]]
function _M.List:selectItem(index, force)
    if index < 0 or index > self.itemCount then return end

    local oldIndex = self.selectedIndex
    local oldItem = self.selectedIndex > 0 and self.items[self.selectedIndex] or nil

    self.selectedIndex = index

    -- 重绘旧选中项
    if oldIndex >= 0 and oldIndex >= self.visibleStartIndex and oldIndex <= self.visibleEndIndex then
        self:_markItemDirty(oldIndex)
    end

    -- 重绘新选中项
    if index >= 0 and index >= self.visibleStartIndex and index <= self.visibleEndIndex then
        self:_markItemDirty(index)
    end

    -- 触发事件
    if force or (index ~= oldIndex and index > 0) then
        local newItem = self.items[index]
        self:emit("selectionChanged", oldIndex, index, oldItem, newItem)
    end
end
--[[
    选择第一项
]]
function _M.List:selectFirst()
    if self.itemCount > 0 then
        self:selectItem(1)
    end
end
--[[
    选择最后一项
]]
function _M.List:selectLast()
    if self.itemCount > 0 then
        self:selectItem(self.itemCount)
    end
end
--============================================
-- 位置计算
--============================================
--[[
    根据 Y 坐标获取项
    @param y number Y 坐标（相对于列表）
    @return table|nil {index, data, y}
]]
function _M.List:getItemAtPosition(y)
    if y < 0 or y >= self.height then return nil end

    local index = self.visibleStartIndex + (y // self.itemHeight)

    if index < 1 or index > self.itemCount then return nil end

    local itemY = (index - self.visibleStartIndex) * self.itemHeight

    return {
        index = index,
        data = self.items[index],
        y = itemY
    }
end
--[[
    获取项的 Y 坐标
    @param index number 索引
    @return number Y 坐标
]]
function _M.List:getItemY(index)
    return (index - 1) * self.itemHeight - self.scrollY
end
--============================================
-- 滚动控制
--============================================
--[[
    滚动到指定项
    @param index number 索引
]]
function _M.List:scrollToItem(index)
    if index < 1 or index > self.itemCount then return end

    local itemY = (index - 1) * self.itemHeight
    local contentHeight = self.height
    if self.showScrollbar then
        contentHeight = contentHeight - self.scrollbarWidth
    end

    local targetY = itemY - contentHeight / 2 + self.itemHeight / 2
    self:scrollTo(self.scrollX, targetY)
end
--[[
    滚动到选中项
]]
function _M.List:scrollToSelected()
    if self.selectedIndex > 0 then
        self:scrollToItem(self.selectedIndex)
    end
end
--============================================
-- 标记脏区域
--============================================
--[[
    标记单项为脏
    @param index number 索引
]]
function _M.List:_markItemDirty(_)

    self:mark_dirty()
end
--============================================
-- 渲染
--============================================
--[[
    渲染列表
    @param renderer table 渲染器
    @param theme table 主题
]]
function _M.List:render(renderer,_)
    if not self.flags.visible then return end

    local x, y = self.x, self.y

    -- 渲染背景
    renderer:fill(x, y, self.width, self.height, " ", self.colors.bg)

    -- 渲染边框
    if self.showScrollbar then
        renderer:border(x, y, self.width, self.height - self.scrollbarWidth, "single", self.colors.border)
    else
        renderer:border(x, y, self.width, self.height, "single", self.colors.border)
    end

    -- 渲染表头
    self:_renderHeader(renderer, x, y)

    -- 渲染列表项（虚拟滚动）
    self:_renderItems(renderer, x, y)

    -- 渲染滚动条
    if self.showScrollbar then
        self:_renderScrollbar(renderer, x, y)
    end
end
--[[
    渲染表头
    @param renderer table 渲染器
    @param x number X 坐标
    @param y number Y 坐标
]]
function _M.List:_renderHeader(renderer, x, y)
    local headerY = y + 1

    -- 表头背景
    renderer:fill(x + 1, headerY, self.width - 2, 1, " ", self.colors.headerBg)

    -- 列标题
    local colX = x + 1
    for _, col in ipairs(self.columns) do
        renderer:text(colX, headerY, _M.truncateText(col.title, col.width), self.colors.headerFg)
        colX = colX + col.width
    end
end
--[[
    渲染列表项（虚拟滚动核心）
    @param renderer table 渲染器
    @param x number X 坐标
    @param y number Y 坐标
]]
function _M.List:_renderItems(renderer, x, y)
    -- 计算内容区域
    local contentY = y + 2  -- 表头占一行

    -- 只渲染可见项
    for i = self.visibleStartIndex, self.visibleEndIndex do
        local item = self.items[i]
        if not item then break end

        local itemY = contentY + (i - self.visibleStartIndex) * self.itemHeight
        self:_renderItem(renderer, x, itemY, i, item)
    end
end
--[[
    渲染单项
    @param renderer table 渲染器
    @param x number X 坐标
    @param y number Y 坐标
    @param index number 索引
    @param item table 项数据
]]
function _M.List:_renderItem(renderer, x, y, index, item)
    -- 确定颜色
    local bg = self.colors.itemBg
    local fg = self.colors.fg

    if index == self.selectedIndex then
        bg = self.colors.itemSelected
        fg = self.colors.itemSelectedText
    elseif index == self.hoverIndex then
        bg = self.colors.itemHover
    end

    -- 未读邮件高亮（已读邮件保持默认前景色）
    if item.unread then
        fg = Style.color(255, 255, 255)
    end

    -- 绘制背景
    renderer:fill(x + 1, y, self.width - 2, self.itemHeight, " ", bg)

    -- 绘制内容
    local colX = x + 1

    for colIdx, col in ipairs(self.columns) do
        local value

        if colIdx == 1 then
            -- 选择框/状态图标
            if item.unread then
                value = "●"  -- 未读
            elseif item.starred then
                value = "★"  -- 星标
            elseif item.attachment then
                value = "📎"
            else
                value = " "
            end
        elseif col.data then
            value = item[col.data] or ""
        else
            value = item[col.title] or ""
        end

        -- 截断文本
        value = _M.truncateText(tostring(value), col.width)

        renderer:text(colX, y, value, fg, bg)
        colX = colX + col.width
    end
end
--[[
    渲染滚动条
    @param renderer table 渲染器
    @param x number X 坐标
    @param y number Y 坐标
]]
function _M.List:_renderScrollbar(renderer, x, y)
    local sbX = x + self.width - 1
    local sbY = y + 1
    local sbHeight = self.height - 2

    -- 滚动条轨道
    renderer:fill(sbX, sbY, 1, sbHeight, " ", self.colors.scrollbar)

    -- 计算滑块位置
    if self.scrollHeight > 0 then
        local ratio = self.scrollY / (self.scrollHeight - self.height)
        local thumbHeight = math.max(2, (sbHeight * self.height // self.scrollHeight))
        local thumbY = sbY + math.floor(ratio * (sbHeight - thumbHeight))

        -- 绘制滑块
        renderer:fill(sbX, thumbY, 1, thumbHeight, " ", self.colors.scrollbarThumb)
    end
end
--============================================
-- 事件处理
--============================================
--[[
    处理项点击
    @param index number 索引
    @param item table 项数据
    @param event table 事件
]]
function _M.List:_handleItemClick(index, item, event)
    -- 切换选择
    self:selectItem(index)

    -- 触发回调
    if self.onItemClick then
        self:onItemClick(index, item, event)
    end

    self:emit("itemClick", index, item, event)
end
--============================================
-- 键盘导航
--============================================
--[[
    处理键盘事件
    @param event table 事件
    @return boolean 是否处理
]]
function _M.List:handleKeyEvent(event)
    if not self.flags.enabled then return false end

    if event.type == Event.EventType.KEY_PRESS then
    -- [REFACTOR: deep nesting detected, depth=4]
        if event.key == "up" or event.key == "UpArrow" then
            if self.selectedIndex > 1 then
                self:selectItem(self.selectedIndex - 1)
                self:scrollToSelected()
            end
            return true
        elseif event.key == "down" or event.key == "DownArrow" then
            if self.selectedIndex < self.itemCount then
                self:selectItem(self.selectedIndex + 1)
                self:scrollToSelected()
            end
            return true
        elseif event.key == "home" then
            self:selectFirst()
            self:scrollToTop()
            return true
        elseif event.key == "end" then
            self:selectLast()
            self:scrollToBottom()
            return true
        elseif event.key == "return" or event.key == "enter" then
            if self.selectedIndex > 0 then
                local item = self.items[self.selectedIndex]
                if self.onItemActivate then
                    self:onItemActivate(self.selectedIndex, item)
                end
                self:emit("itemActivate", self.selectedIndex, item)
            end
            return true
        end
    end

    return false
end
--============================================
-- 导出
--============================================
_M.List = setmetatable({}, { __index = Base.Widget })
-- 添加快捷方法
_M.List.new = _M.new
return _M
