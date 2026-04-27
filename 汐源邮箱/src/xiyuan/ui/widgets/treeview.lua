--[[
    GUI TreeView Widget
    GUI 树形列表控件
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    Tree view widget with expand/collapse, level indentation, and icon support
    支持展开/折叠、层级缩进、图标显示的树形列表控件
    Author: Microbiosis (明微)
    @version 1.1.0  -- Lua 5.5 optimized
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
--[[
    创建树形列表
    @param options table 配置选项
    @return TreeView
]]
function _M.new(options)
    options = options or {}

    local tree = Base.new()
    setmetatable(tree, { __index = _M.TreeView })

    -- 基本属性
    tree.type = "TreeView"
    tree.width = options.width or 40
    tree.height = options.height or 20

    -- 树形数据
    tree.nodes = options.nodes or {}  -- 根节点列表
    tree.root = _M._buildTree(tree.nodes)

    -- 显示配置
    tree.nodeHeight = options.nodeHeight or 2
    tree.indentWidth = options.indentWidth or 3  -- 每层缩进宽度
    tree.showIcons = options.showIcons ~= false  -- 显示图标
    tree.showLines = options.showLines ~= false   -- 显示连接线

    -- 展开状态
    tree.expandedNodes = {}  -- nodeId -> boolean

    -- 选择
    tree.selectedNode = nil
    tree.multiSelect = options.multiSelect or false
    tree.selectedNodes = {}

    -- 滚动
    tree.scrollY = 0
    tree.scrollHeight = 0
    tree.showScrollbar = options.showScrollbar ~= false
    tree.scrollbarWidth = 2

    -- 颜色配置
    tree.colors = {
        bg = options.bgColor or Style.color(25, 25, 25),
        fg = options.fgColor or Style.color(255, 255, 255),
        nodeBg = Style.color(30, 30, 30),
        nodeHover = Style.color(40, 40, 40),
        nodeSelected = Style.color(0, 80, 150),
        nodeExpanded = Style.color(50, 50, 50),
        nodeCollapsed = Style.color(35, 35, 35),
        line = Style.color(80, 80, 80),
        icon = Style.color(150, 150, 150),
        expandIcon = Style.color(200, 200, 200),
    }

    -- 状态
    tree.flags = {
        visible = true,
        enabled = true,
        focused = false,
    }

    -- 悬停节点
    tree.hoverNode = nil

    -- 可见节点列表（扁平化用于渲染）
    tree.visibleNodes = {}

    -- 启用事件
    Event.enable_events(tree)

    -- 绑定事件
    tree:_bindEvents()

    -- 初始化
    tree:_updateVisibleNodes()

    return tree
end
--[[
    TreeView 元表
]]
_M.TreeView = setmetatable({}, { __index = Base.Widget })
--============================================
-- 内部工具函数
--============================================
--[[
    构建树结构
    @param nodes table 节点数据列表
    @return table 根节点列表
]]
function _M._buildTree(nodes)
    local function processNode(nodeData, parent)
        local node = {
            id = nodeData.id or ("node_" .. tostring(nodeData)),
            text = nodeData.text or tostring(nodeData),
            icon = nodeData.icon,  -- 图标名称
            data = nodeData.data,  -- 用户数据
            parent = parent,
            children = {},
            level = parent and (parent.level + 1) or 0,
            expanded = false,
            hasChildren = false,
        }

        -- 处理子节点
        if nodeData.children and #nodeData.children > 0 then
            node.hasChildren = true
            for _, childData in ipairs(nodeData.children) do
                table.insert(node.children, processNode(childData, node))
            end
        end

        return node
    end

    local roots = {}
    for _, nodeData in ipairs(nodes) do
        table.insert(roots, processNode(nodeData, nil))
    end
    return roots
end
--============================================
-- 事件绑定
--============================================
function _M.TreeView:_bindEvents()
    -- 点击事件：切换展开状态或选择节点
    Event.on(self, Event.EventType.CLICK, function(event)
        local node = self:getNodeAtPosition(event.pos.y)
        if node then
            -- 检查是否点击了展开/折叠按钮
            if node.hasChildren then
                local expandX = (node.level * self.indentWidth) + 1
                if event.pos.x >= expandX and event.pos.x <= expandX + 1 then
                    self:toggleNode(node.id)
                    return
                end
            end
            -- 选择节点
            self:selectNode(node.id)
        end
    end)

    -- 双击事件：切换展开状态
    Event.on(self, Event.EventType.CUSTOM .. "_dblclick", function(event)
        local node = self:getNodeAtPosition(event.pos.y)
        if node and node.hasChildren then
            self:toggleNode(node.id)
        end
    end)

    -- 悬停事件
    Event.on(self, Event.EventType.MOVE, function(event)
        local node = self:getNodeAtPosition(event.pos.y)
        if node ~= self.hoverNode then
            self.hoverNode = node
        end
    end)

    -- 滚动事件
    Event.on(self, Event.EventType.SCROLL, function(event)
        self:scrollBy(0, event.deltaY or 1)
    end)
end
--============================================
-- 节点管理
--============================================
--[[
    添加根节点
    @param nodeData table 节点数据
    @return string 节点ID
]]
function _M.TreeView:addNode(nodeData)
    local node = {
        id = nodeData.id or ("node_" .. #self.root + 1),
        text = nodeData.text or "",
        icon = nodeData.icon,
        data = nodeData.data,
        parent = nil,
        children = {},
        level = 0,
        expanded = false,
        hasChildren = false,
    }

    -- 处理子节点
    if nodeData.children then
        local function addChildren(parentNode, children)
            for _, childData in ipairs(children) do
                local child = {
                    id = childData.id or ("node_" .. #parentNode.children + 1),
                    text = childData.text or "",
                    icon = childData.icon,
                    data = childData.data,
                    parent = parentNode,
                    children = {},
                    level = parentNode.level + 1,
                    expanded = false,
                    hasChildren = false,
                }
                if childData.children then
                    child.hasChildren = true
                    addChildren(child, childData.children)
                end
                table.insert(parentNode.children, child)
            end
        end
        if #nodeData.children > 0 then
            node.hasChildren = true
            addChildren(node, nodeData.children)
        end
    end

    table.insert(self.root, node)
    self:_updateVisibleNodes()
    return node.id
end
--[[
    添加子节点
    @param parentId string 父节点ID
    @param nodeData table 节点数据
    @return string|nil 节点ID
]]
function _M.TreeView:addChildNode(parentId, nodeData)
    local parent = self:findNode(self.root, parentId)
    if not parent then return nil end

    local node = {
        id = nodeData.id or ("node_" .. #parent.children + 1),
        text = nodeData.text or "",
        icon = nodeData.icon,
        data = nodeData.data,
        parent = parent,
        children = {},
        level = parent.level + 1,
        expanded = false,
        hasChildren = false,
    }

    -- 处理子节点
    if nodeData.children then
        local function addChildren(pNode, children)
            for _, childData in ipairs(children) do
                local child = {
                    id = childData.id or ("node_" .. #pNode.children + 1),
                    text = childData.text or "",
                    icon = childData.icon,
                    data = childData.data,
                    parent = pNode,
                    children = {},
                    level = pNode.level + 1,
                    expanded = false,
                    hasChildren = false,
                }
                if childData.children then
                    child.hasChildren = true
                    addChildren(child, childData.children)
                end
                table.insert(pNode.children, child)
            end
        end
        if #nodeData.children > 0 then
            node.hasChildren = true
            addChildren(node, nodeData.children)
        end
    end

    table.insert(parent.children, node)
    parent.hasChildren = true

    -- 如果父节点已展开，更新可见节点
    if self.expandedNodes[parentId] then
        self:_updateVisibleNodes()
    end

    return node.id
end
--[[
    查找节点（递归）
    @param nodes table 节点列表
    @param id string 节点ID
    @return table|nil
]]
function _M.TreeView:findNode(nodes, id)
    for _, node in ipairs(nodes) do
    -- [REFACTOR: deep nesting detected, depth=4]
        if node.id == id then
            return node
        end
        if #node.children > 0 then
            local found = self:findNode(node.children, id)
            if found then return found end
        end
    end
    return nil
end
--[[
    删除节点
    @param id string 节点ID
    @return boolean 是否成功
]]
function _M.TreeView:removeNode(id)
    local removed = self:_removeNodeFromList(self.root, id)
    if removed then
        -- 清理展开状态
        self.expandedNodes[id] = nil
        -- 清理选择
        if self.selectedNode == id then
            self.selectedNode = nil
        end
        self:_updateVisibleNodes()
    end
    return removed
end
--[[
    从列表中删除节点（递归）
    @param nodes table 节点列表
    @param id string 节点ID
    @return boolean
]]
function _M.TreeView:_removeNodeFromList(nodes, id)
    for i, node in ipairs(nodes) do
    -- [REFACTOR: deep nesting detected, depth=5]
        if node.id == id then
            table.remove(nodes, i)
            return true
        end
        if #node.children > 0 then
            if self:_removeNodeFromList(node.children, id) then
                -- 检查是否需要更新 hasChildren
                if #node.children == 0 then
                    node.hasChildren = false
                end
                return true
            end
        end
    end
    return false
end
--============================================
-- 展开/折叠
--============================================
--[[
    展开节点
    @param id string 节点ID
]]
function _M.TreeView:expandNode(id)
    if self.expandedNodes[id] then return end
    self.expandedNodes[id] = true
    local node = self:findNode(self.root, id)
    if node then
        node.expanded = true
    end
    self:_updateVisibleNodes()

    -- 触发事件
    Event.emit(self, Event.EventType.CUSTOM .. "_node_expanded", {
        nodeId = id,
        node = node,
    })
end
--[[
    折叠节点
    @param id string 节点ID
]]
function _M.TreeView:collapseNode(id)
    if not self.expandedNodes[id] then return end
    self.expandedNodes[id] = nil
    local node = self:findNode(self.root, id)
    if node then
        node.expanded = false
    end
    self:_updateVisibleNodes()

    -- 触发事件
    Event.emit(self, Event.EventType.CUSTOM .. "_node_collapsed", {
        nodeId = id,
        node = node,
    })
end
--[[
    切换展开状态
    @param id string 节点ID
]]
function _M.TreeView:toggleNode(id)
    if self.expandedNodes[id] then
        self:collapseNode(id)
    else
        self:expandNode(id)
    end
end
--[[
    展开所有节点
]]
function _M.TreeView:expandAll()
    local function expandRecursive(nodes)
        for _, node in ipairs(nodes) do
            if node.hasChildren then
                self.expandedNodes[node.id] = true
                node.expanded = true
                expandRecursive(node.children)
            end
        end
    end
    expandRecursive(self.root)
    self:_updateVisibleNodes()
end
--[[
    折叠所有节点
]]
function _M.TreeView:collapseAll()
    local function collapseRecursive(nodes)
        for _, node in ipairs(nodes) do
            if node.hasChildren then
                self.expandedNodes[node.id] = nil
                node.expanded = false
                collapseRecursive(node.children)
            end
        end
    end
    collapseRecursive(self.root)
    self:_updateVisibleNodes()
end
--============================================
-- 选择管理
--============================================
--[[
    选择节点
    @param id string 节点ID
]]
function _M.TreeView:selectNode(id)
    local oldSelected = self.selectedNode
    self.selectedNode = id

    local node = self:findNode(self.root, id)

    -- 触发选择事件
    Event.emit(self, Event.EventType.SELECTION_CHANGED, {
        oldNode = oldSelected,
        newNode = id,
        node = node,
    })
end
--[[
    获取选中的节点
    @return table|nil
]]
function _M.TreeView:getSelectedNode()
    if not self.selectedNode then return nil end
    return self:findNode(self.root, self.selectedNode)
end
--============================================
-- 可见节点更新
--============================================
--[[
    更新可见节点列表（扁平化树）
]]
function _M.TreeView:_updateVisibleNodes()
    self.visibleNodes = {}
    self.scrollHeight = 0

    local function processNode(node)
        table.insert(self.visibleNodes, node)
        self.scrollHeight = self.scrollHeight + self.nodeHeight

        -- 如果展开，递归处理子节点
        if node.hasChildren and self.expandedNodes[node.id] then
            for _, child in ipairs(node.children) do
                processNode(child)
            end
        end
    end

    for _, rootNode in ipairs(self.root) do
        processNode(rootNode)
    end
end
--============================================
-- 位置计算
--============================================
--[[
    获取指定Y坐标处的节点
    @param y number Y坐标
    @return table|nil
]]
function _M.TreeView:getNodeAtPosition(y)
    local index = (y + self.scrollY) // self.nodeHeight + 1
    if index >= 1 and index <= #self.visibleNodes then
        return self.visibleNodes[index]
    end
    return nil
end
--[[
    获取节点的Y坐标
    @param id string 节点ID
    @return number Y坐标
]]
function _M.TreeView:getNodeY(id)
    for i, node in ipairs(self.visibleNodes) do
        if node.id == id then
            return (i - 1) * self.nodeHeight - self.scrollY
        end
    end
    return -1
end
--============================================
-- 滚动
--============================================
--[[
    滚动到指定节点
    @param id string 节点ID
]]
function _M.TreeView:scrollToNode(id)
    for i, node in ipairs(self.visibleNodes) do
        if node.id == id then
            self:scrollTo(i * self.nodeHeight - self.height // 2)
            return
        end
    end
end
--[[
    滚动到位置
    @param y number Y坐标
]]
function _M.TreeView:scrollTo(y)
    local maxScrollY = math.max(0, self.scrollHeight - self.height)
    self.scrollY = math.max(0, math.min(y, maxScrollY))
end
--[[
    滚动
    @param dx number X方向
    @param dy number Y方向
]]
function _M.TreeView:scrollBy(_, dy)
    self:scrollTo(self.scrollY + dy)
end
--============================================
-- 数据更新
--============================================
--[[
    更新树数据
    @param nodes table 节点数据列表
]]
function _M.TreeView:setNodes(nodes)
    self.nodes = nodes or {}
    self.root = _M._buildTree(self.nodes)
    self.selectedNode = nil
    self.expandedNodes = {}
    self:_updateVisibleNodes()
end
--[[
    获取树数据
    @return table
]]
function _M.TreeView:getNodes()
    return self.nodes
end
--============================================
-- 渲染相关方法（由渲染器调用）
--============================================
--[[
    获取可见范围
    @return number startIndex, number endIndex
]]
function _M.TreeView:getVisibleRange()
    local startIndex = math.max(1, (self.scrollY // self.nodeHeight) + 1)
    local visibleCount = math.ceil(self.height / self.nodeHeight) + 1
    local endIndex = math.min(#self.visibleNodes, startIndex + visibleCount - 1)
    return startIndex, endIndex
end
--[[
    获取节点渲染信息
    @param node table 节点
    @param index number 索引
    @return table 渲染信息
]]
function _M.TreeView:getNodeRenderInfo(node, index)
    local y = (index - 1) * self.nodeHeight - self.scrollY
    local indent = node.level * self.indentWidth
    local iconWidth = self.showIcons and 2 or 0

    return {
        y = y,
        indent = indent,
        iconWidth = iconWidth,
        textX = indent + iconWidth + 2,
        textWidth = self.width - indent - iconWidth - 2,
    }
end
return _M
