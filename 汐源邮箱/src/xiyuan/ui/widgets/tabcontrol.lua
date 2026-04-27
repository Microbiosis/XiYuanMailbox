--[[
    GUI TabControl Widget
    GUI 标签页控件
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    Tab control widget with multi-tab switching, close button, and drag-to-reorder support
    支持多标签切换、关闭按钮、拖拽排序的标签页控件
    Author: Microbiosis (明微)
    @version 1.1.0  -- Lua 5.5 optimized
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
-- Tab 位置
_M.TabPosition = {
    TOP = "top",
    BOTTOM = "bottom",
    LEFT = "left",
    RIGHT = "right",
}
-- Tab 对齐方式
_M.TabAlignment = {
    START = "start",
    CENTER = "center",
    END = "end",
    FILL = "fill",
}
--[[
    创建标签页控件
    @param options table 配置选项
    @return TabControl
]]
function _M.new(options)
    options = options or {}

    local tabcontrol = Base.new()
    setmetatable(tabcontrol, { __index = _M.TabControl })

    -- 基本属性
    tabcontrol.type = "TabControl"
    tabcontrol.width = options.width or 60
    tabcontrol.height = options.height or 20

    -- Tab 配置
    tabcontrol.tabs = {}  -- Tab 列表
    tabcontrol.activeTab = nil  -- 当前活动 Tab
    tabcontrol.activeIndex = -1  -- 当前活动索引

    -- Tab 栏设置
    tabcontrol.tabPosition = options.tabPosition or _M.TabPosition.TOP
    tabcontrol.tabAlignment = options.tabAlignment or _M.TabAlignment.START
    tabcontrol.tabHeight = options.tabHeight or 3  -- 垂直方向（top/bottom）
    tabcontrol.tabWidth = options.tabWidth or 15   -- 水平方向（left/right）
    tabcontrol.tabBarSize = options.tabBarSize or 3  -- Tab 栏整体尺寸
    tabcontrol.showTabBar = options.showTabBar ~= false

    -- Tab 内容设置
    tabcontrol.contentPadding = options.contentPadding or 1

    -- Tab 外观
    tabcontrol.showIcons = options.showIcons ~= false
    tabcontrol.showText = options.showText ~= false
    tabcontrol.showCloseButton = options.showCloseButton ~= false
    tabcontrol.tabMinWidth = options.tabMinWidth or 10
    tabcontrol.tabMaxWidth = options.tabMaxWidth or 30

    -- 滚动支持（Tab 过多时）
    tabcontrol.scrollable = options.scrollable ~= false
    tabcontrol.tabScrollX = 0
    tabcontrol.showTabScrollButtons = false

    -- 拖拽排序
    tabcontrol.draggable = options.draggable or false
    tabcontrol.draggingTab = nil
    tabcontrol.dragOffset = 0

    -- 颜色配置
    tabcontrol.colors = {
        bg = options.bgColor or Style.color(25, 25, 25),
        fg = options.fgColor or Style.color(255, 255, 255),
        tabBarBg = Style.color(35, 35, 35),
        tabBg = Style.color(30, 30, 30),
        tabHover = Style.color(40, 40, 40),
        tabActive = Style.color(30, 30, 30),  -- 活动 Tab 背景（与内容区融合）
        tabActiveBorder = Style.color(0, 80, 150),  -- 活动 Tab 边框
        tabText = Style.color(180, 180, 180),
        tabActiveText = Style.color(255, 255, 255),
        tabBorder = Style.color(60, 60, 60),
        closeButton = Style.color(150, 150, 150),
        closeButtonHover = Style.color(255, 100, 100),
        scrollButton = Style.color(80, 80, 80),
        scrollButtonHover = Style.color(100, 100, 100),
        dropIndicator = Style.color(0, 120, 220),
    }

    -- 状态
    tabcontrol.flags = {
        visible = true,
        enabled = true,
        focused = false,
    }

    -- 内容区域
    tabcontrol.contentRect = {
        x = 0,
        y = 0,
        width = 0,
        height = 0,
    }

    -- Tab 宽度缓存（动态 Tab 宽度）
    tabcontrol.tabWidths = {}

    -- 启用事件
    Event.enable_events(tabcontrol)

    -- 绑定事件
    tabcontrol:_bindEvents()

    -- 初始化内容区域
    tabcontrol:_updateContentRect()

    return tabcontrol
end
--[[
    TabControl 元表
]]
_M.TabControl = setmetatable({}, { __index = Base.Widget })
--============================================
-- Tab 定义
--============================================
--[[
    Tab 默认属性
]]
_M.Tab = {
    id = nil,           -- 唯一标识
    title = "",         -- 显示标题
    icon = nil,         -- 图标
    content = nil,      -- 内容（可以是任意数据）
    closable = true,    -- 是否可关闭
    enabled = true,     -- 是否启用
    badge = nil,        -- 徽章（如通知数量）
}
--============================================
-- 事件绑定
--============================================
function _M.TabControl:_bindEvents()
    -- 点击事件
    Event.on(self, Event.EventType.CLICK, function(event)
        local clickedTab, clickedType = self:getTabAtPosition(event.pos.x, event.pos.y)

        if clickedTab then
            if clickedType == "close" then
                -- 点击关闭按钮
                self:closeTab(clickedTab.id)
            else
                -- 点击 Tab 标题
                self:setActiveTab(clickedTab.id)
            end
        end
    end)

    -- 悬停事件
    Event.on(self, Event.EventType.MOVE, function(event)
        self:getTabAtPosition(event.pos.x, event.pos.y)
        -- 可以用于更新悬停状态
    end)

    -- 拖拽开始
    if self.draggable then
    -- [REFACTOR: deep nesting detected, depth=4]
        Event.on(self, Event.EventType.CUSTOM .. "_drag_start", function(event)
            local tab, _ = self:getTabAtPosition(event.pos.x, event.pos.y)
            if tab then
                self.draggingTab = tab
                self.dragOffset = 0
            end
        end)

        -- 拖拽移动
        Event.on(self, Event.EventType.DRAG, function(event)
            if self.draggingTab then
                self.dragOffset = self.dragOffset + (event.deltaX or 0)
                -- 可以触发重新排序逻辑
            end
        end)

        -- 拖拽结束
        Event.on(self, Event.EventType.CUSTOM .. "_drag_end", function(_)
            if self.draggingTab then
                local targetIndex = self:getDropTargetIndex()
                if targetIndex then
                    self:moveTab(self.draggingTab.id, targetIndex)
                end
                self.draggingTab = nil
                self.dragOffset = 0
            end
        end)
    end

    -- 滚动事件（Tab 栏滚动）
    Event.on(self, Event.EventType.SCROLL, function(event)
        if self.scrollable and self.showTabScrollButtons then
            self.tabScrollX = self.tabScrollX + (event.deltaX or 0)
            self.tabScrollX = math.max(0, math.min(self.tabScrollX, self:getMaxTabScrollX()))
        end
    end)
end
--============================================
-- Tab 管理
--============================================
--[[
    添加 Tab
    @param tabDef table Tab 定义
    @param index number|nil 插入位置
    @return string Tab ID
]]
function _M.TabControl:addTab(tabDef, index)
    local tab = {
        id = tabDef.id or ("tab_" .. #self.tabs + 1),
        title = tabDef.title or "新标签页",
        icon = tabDef.icon,
        content = tabDef.content,
        closable = tabDef.closable ~= false,
        enabled = tabDef.enabled ~= false,
        badge = tabDef.badge,
    }

    if index and index >= 1 and index <= #self.tabs + 1 then
        table.insert(self.tabs, index, tab)
    else
        table.insert(self.tabs, tab)
        index = #self.tabs
    end

    -- 计算 Tab 宽度
    self:_updateTabWidth(tab.id)

    -- 如果是第一个 Tab，自动激活
    if #self.tabs == 1 then
        self:setActiveTab(tab.id)
    end

    -- 触发添加事件
    Event.emit(self, Event.EventType.CUSTOM .. "_tab_added", {
        tab = tab,
        index = index,
    })

    return tab.id
end
--[[
    插入 Tab（别名）
]]
function _M.TabControl:insertTab(index, tabDef)
    return self:addTab(tabDef, index)
end
--[[
    移除 Tab
    @param id string Tab ID
    @return boolean 是否成功
]]
function _M.TabControl:removeTab(id)
    local index = self:getTabIndex(id)
    if index < 1 then return false end

    local tab = self.tabs[index]

    -- 检查是否可以关闭
    local canClose = true
    Event.emit(self, Event.EventType.CUSTOM .. "_tab_close_request", {
        tab = tab,
        index = index,
        preventClose = function() canClose = false end,
    })

    if not canClose then return false end

    -- 移除
    table.remove(self.tabs, index)
    table.remove(self.tabWidths, index)

    -- 如果关闭的是活动 Tab，激活其他
    if self.activeIndex == index then
        if #self.tabs > 0 then
            local newIndex = math.min(index, #self.tabs)
            self:setActiveTabByIndex(newIndex)
        else
            self.activeTab = nil
            self.activeIndex = -1
        end
    elseif self.activeIndex > index then
        self.activeIndex = self.activeIndex - 1
    end

    -- 触发关闭事件
    Event.emit(self, Event.EventType.CUSTOM .. "_tab_closed", {
        tabId = id,
        index = index,
    })

    return true
end
--[[
    关闭 Tab（别名）
]]
function _M.TabControl:closeTab(id)
    return self:removeTab(id)
end
--[[
    关闭当前 Tab
    @return boolean
]]
function _M.TabControl:closeActiveTab()
    if self.activeTab then
        return self:closeTab(self.activeTab.id)
    end
    return false
end
--[[
    关闭所有 Tab
    @param keepFirst boolean 是否保留第一个
    @return number 关闭的数量
]]
function _M.TabControl:closeAllTabs(keepFirst)
    local count = 0
    while #self.tabs > 0 do
        if keepFirst and #self.tabs == 1 then break end
        local tab = self.tabs[#self.tabs]
        if self:closeTab(tab.id) then
            count = count + 1
        else
            break
        end
    end
    return count
end
--[[
    移动 Tab
    @param id string Tab ID
    @param newIndex number 新位置
]]
function _M.TabControl:moveTab(id, newIndex)
    local oldIndex = self:getTabIndex(id)
    if oldIndex < 1 or newIndex < 1 or newIndex > #self.tabs then return end
    if oldIndex == newIndex then return end

    -- 移动数据
    local tab = table.remove(self.tabs, oldIndex)
    local width = table.remove(self.tabWidths, oldIndex)
    table.insert(self.tabs, newIndex, tab)
    table.insert(self.tabWidths, newIndex, width)

    -- 更新活动索引
    if self.activeIndex == oldIndex then
        self.activeIndex = newIndex
    elseif oldIndex < self.activeIndex and newIndex >= self.activeIndex then
        self.activeIndex = self.activeIndex - 1
    elseif oldIndex > self.activeIndex and newIndex <= self.activeIndex then
        self.activeIndex = self.activeIndex + 1
    end

    -- 触发重排事件
    Event.emit(self, Event.EventType.CUSTOM .. "_tab_reordered", {
        tabId = id,
        oldIndex = oldIndex,
        newIndex = newIndex,
    })
end
--============================================
-- Tab 选择
--============================================
--[[
    设置活动 Tab
    @param id string Tab ID
    @return boolean 是否成功
]]
function _M.TabControl:setActiveTab(id)
    local index = self:getTabIndex(id)
    if index < 1 then return false end

    local oldIndex = self.activeIndex
    local oldTab = self.activeTab

    self.activeIndex = index
    self.activeTab = self.tabs[index]

    -- 确保活动 Tab 可见（滚动到可见区域）
    if self.scrollable then
        self:_ensureTabVisible(index)
    end

    -- 触发切换事件
    Event.emit(self, Event.EventType.TAB_CHANGED, {
        oldIndex = oldIndex,
        oldTab = oldTab,
        newIndex = index,
        newTab = self.activeTab,
    })

    return true
end
--[[
    按索引设置活动 Tab
    @param index number 索引
    @return boolean
]]
function _M.TabControl:setActiveTabByIndex(index)
    if index < 1 or index > #self.tabs then return false end
    return self:setActiveTab(self.tabs[index].id)
end
--[[
    获取活动 Tab
    @return table|nil
]]
function _M.TabControl:getActiveTab()
    return self.activeTab
end
--[[
    获取活动 Tab 内容
    @return any
]]
function _M.TabControl:getActiveContent()
    if self.activeTab then
        return self.activeTab.content
    end
    return nil
end
--============================================
-- Tab 查询
--============================================
--[[
    获取 Tab 索引
    @param id string Tab ID
    @return number 索引（1-based），未找到返回 -1
]]
function _M.TabControl:getTabIndex(id)
    for i, tab in ipairs(self.tabs) do
        if tab.id == id then
            return i
        end
    end
    return -1
end
--[[
    获取 Tab
    @param id string Tab ID
    @return table|nil
]]
function _M.TabControl:getTab(id)
    local index = self:getTabIndex(id)
    if index > 0 then
        return self.tabs[index]
    end
    return nil
end
--[[
    获取 Tab 数量
    @return number
]]
function _M.TabControl:getTabCount()
    return #self.tabs
end
--[[
    获取所有 Tab
    @return table
]]
function _M.TabControl:getTabs()
    return self.tabs
end
--============================================
-- Tab 内容更新
--============================================
--[[
    更新 Tab 内容
    @param id string Tab ID
    @param content any 新内容
]]
function _M.TabControl:setTabContent(id, content)
    local tab = self:getTab(id)
    if tab then
        tab.content = content
    end
end
--[[
    更新 Tab 标题
    @param id string Tab ID
    @param title string 新标题
]]
function _M.TabControl:setTabTitle(id, title)
    local tab = self:getTab(id)
    if tab then
        tab.title = title
        self:_updateTabWidth(id)
    end
end
--[[
    更新 Tab 图标
    @param id string Tab ID
    @param icon string|nil 新图标
]]
function _M.TabControl:setTabIcon(id, icon)
    local tab = self:getTab(id)
    if tab then
        tab.icon = icon
        self:_updateTabWidth(id)
    end
end
--[[
    设置 Tab 徽章
    @param id string Tab ID
    @param badge number|string|nil 徽章值
]]
function _M.TabControl:setTabBadge(id, badge)
    local tab = self:getTab(id)
    if tab then
        tab.badge = badge
        self:_updateTabWidth(id)
    end
end
--============================================
-- Tab 宽度计算
--============================================
--[[
    计算 Tab 宽度
    @param id string Tab ID
]]
function _M.TabControl:_updateTabWidth(id)
    local tab = self:getTab(id)
    if not tab then return end

    local width = 0

    -- 图标宽度
    if self.showIcons and tab.icon then
        width = width + 2
    end

    -- 标题宽度
    if self.showText then
        width = width + #tab.title + 2  -- 两侧各1空格
    end

    -- 关闭按钮宽度
    if self.showCloseButton and tab.closable then
        width = width + 3  -- [x]
    end

    -- 徽章宽度
    if tab.badge then
        local badgeText = tostring(tab.badge)
        width = width + #badgeText + 2
    end

    -- 限制宽度
    width = math.max(self.tabMinWidth, math.min(width, self.tabMaxWidth))

    local index = self:getTabIndex(id)
    self.tabWidths[index] = width
end
--[[
    获取所有 Tab 的总宽度
    @return number
]]
function _M.TabControl:getTotalTabWidth()
    local total = 0
    for _, width in ipairs(self.tabWidths) do
        total = total + width
    end
    return total
end
--============================================
-- Tab 栏滚动
--============================================
--[[
    获取最大滚动量
    @return number
]]
function _M.TabControl:getMaxTabScrollX()
    local tabBarWidth = self.tabPosition == _M.TabPosition.TOP or
                        self.tabPosition == _M.TabPosition.BOTTOM and self.width or 0
    local totalWidth = self:getTotalTabWidth()
    return math.max(0, totalWidth - tabBarWidth)
end
--[[
    确保 Tab 可见
    @param index number Tab 索引
]]
function _M.TabControl:_ensureTabVisible(index)
    local tabWidth = self.tabWidths[index] or self.tabMinWidth

    -- 计算 Tab 起始位置
    local tabStartX = 0
    for i = 1, index - 1 do
        tabStartX = tabStartX + (self.tabWidths[i] or self.tabMinWidth)
    end
    local tabEndX = tabStartX + tabWidth

    -- 获取可见区域
    local visibleStart = self.tabScrollX
    local visibleEnd = visibleStart + self.width

    -- 如果 Tab 不可见，调整滚动
    if tabStartX < visibleStart then
        self.tabScrollX = tabStartX
    elseif tabEndX > visibleEnd then
        self.tabScrollX = tabEndX - self.width
    end

    self.tabScrollX = math.max(0, math.min(self.tabScrollX, self:getMaxTabScrollX()))
end
--============================================
-- 位置计算
--============================================
--[[
    获取指定位置的 Tab
    @param x number X坐标
    @param y number Y坐标
    @return table|nil, string|nil (tab, clickType)
]]
function _M.TabControl:getTabAtPosition(x, y)
    -- 判断是否在 Tab 栏内
    local tabBarX, tabBarY, tabBarWidth, tabBarHeight = self:getTabBarBounds()

    if x < tabBarX or x >= tabBarX + tabBarWidth or
       y < tabBarY or y >= tabBarY + tabBarHeight then
        return nil, nil
    end

    -- 遍历 Tab 找到点击的
    local currentX = tabBarX - self.tabScrollX
    for i, tab in ipairs(self.tabs) do
    -- [REFACTOR: deep nesting detected, depth=4]
        local tabWidth = self.tabWidths[i] or self.tabMinWidth

        if x >= currentX and x < currentX + tabWidth then
            -- 检查是否点击了关闭按钮
            local clickType = "tab"
            if self.showCloseButton and tab.closable then
                local closeX = currentX + tabWidth - 3
                if x >= closeX and x < closeX + 2 then
                    clickType = "close"
                end
            end
            return tab, clickType
        end

        currentX = currentX + tabWidth
    end

    return nil, nil
end
--[[
    获取 Tab 栏边界
    @return number x, y, width, height
]]
function _M.TabControl:getTabBarBounds()
    local isHorizontal = self.tabPosition == _M.TabPosition.TOP or
                         self.tabPosition == _M.TabPosition.BOTTOM

    if isHorizontal then
        return 0, 0, self.width, self.tabBarSize
    else
        return 0, 0, self.tabBarSize, self.height
    end
end
--============================================
-- 内容区域
--============================================
--[[
    更新内容区域
]]
function _M.TabControl:_updateContentRect()
    if not self.showTabBar then
        self.contentRect = {
            x = 0,
            y = 0,
            width = self.width,
            height = self.height,
        }
        return
    end

    local padding = self.contentPadding

    if self.tabPosition == _M.TabPosition.TOP then
        self.contentRect = {
            x = padding,
            y = self.tabBarSize + padding,
            width = self.width - padding * 2,
            height = self.height - self.tabBarSize - padding * 2,
        }
    elseif self.tabPosition == _M.TabPosition.BOTTOM then
        self.contentRect = {
            x = padding,
            y = padding,
            width = self.width - padding * 2,
            height = self.height - self.tabBarSize - padding * 2,
        }
    elseif self.tabPosition == _M.TabPosition.LEFT then
        self.contentRect = {
            x = self.tabBarSize + padding,
            y = padding,
            width = self.width - self.tabBarSize - padding * 2,
            height = self.height - padding * 2,
        }
    else -- RIGHT
        self.contentRect = {
            x = padding,
            y = padding,
            width = self.width - self.tabBarSize - padding * 2,
            height = self.height - padding * 2,
        }
    end
end
--[[
    获取放下目标索引
    @return number|nil
]]
function _M.TabControl:getDropTargetIndex()
    if not self.draggingTab then return nil end

    local dragIndex = self:getTabIndex(self.draggingTab.id)
    local currentX = -self.tabScrollX

    for i, _ in ipairs(self.tabs) do
        local tabWidth = self.tabWidths[i] or self.tabMinWidth
        local midX = currentX + tabWidth / 2

        if self.dragOffset < midX then
            -- 插入到当前位置之前
            if i == dragIndex then
                return i  -- 在原位
            elseif i < dragIndex then
                return i
            else
                return i
            end
        end

        currentX = currentX + tabWidth
    end

    -- 拖到最后
    return #self.tabs
end
--============================================
-- 渲染辅助方法
--============================================
--[[
    获取 Tab 渲染信息
    @param index number 索引
    @return table|nil
]]
function _M.TabControl:getTabRenderInfo(index)
    if index < 1 or index > #self.tabs then return nil end

    local tab = self.tabs[index]
    local tabWidth = self.tabWidths[index] or self.tabMinWidth

    -- 计算位置
    local isHorizontal = self.tabPosition == _M.TabPosition.TOP or
                         self.tabPosition == _M.TabPosition.BOTTOM
    local tabX, tabY

    if isHorizontal then
        -- 计算累积宽度
        local offsetX = 0
        for i = 1, index - 1 do
            offsetX = offsetX + (self.tabWidths[i] or self.tabMinWidth)
        end
        tabX = offsetX - self.tabScrollX
        tabY = 0
    else
        tabX = 0
        tabY = (index - 1) * self.tabBarSize
    end

    return {
        index = index,
        tab = tab,
        x = tabX,
        y = tabY,
        width = isHorizontal and tabWidth or self.tabBarSize,
        height = isHorizontal and self.tabBarSize or tabWidth,
        isActive = (index == self.activeIndex),
        isEnabled = tab.enabled,
        hasCloseButton = self.showCloseButton and tab.closable,
        hasIcon = self.showIcons and tab.icon,
        hasBadge = tab.badge ~= nil,
        isDragging = (self.draggingTab == tab),
    }
end
return _M
