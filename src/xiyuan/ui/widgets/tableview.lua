--[[
    GUI TableView Widget
    GUI 表格控件

    Table widget with multi-column support, sorting, and cell editing
    支持多列、排序、单元格编辑的表格控件
    Author: Microbiosis (明微)
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
--============================================
-- 辅助函数：初始化默认值
--============================================
--- 初始化列宽
local function initializeColumnWidths(columns)
    local totalWidth = 0
    for _, col in ipairs(columns) do
        col.width = col.width or 20
        col.minWidth = col.minWidth or 5
        totalWidth = totalWidth + col.width
    end
    return totalWidth
end
--- 创建默认颜色配置
local function createDefaultColors(options)
    return {
        bg = options.bgColor or Style.color(25, 25, 25),
        fg = options.fgColor or Style.color(255, 255, 255),
        headerBg = Style.color(40, 40, 40),
        headerFg = Style.color(200, 200, 200),
        headerHover = Style.color(50, 50, 50),
        headerSorted = Style.color(60, 60, 60),
        rowBg = Style.color(30, 30, 30),
        rowAltBg = Style.color(35, 35, 35),
        rowHover = Style.color(45, 45, 45),
        rowSelected = Style.color(0, 80, 150),
        cellBorder = Style.color(60, 60, 60),
        gridLine = Style.color(50, 50, 50),
        sortIndicator = Style.color(200, 200, 200),
        editBg = Style.color(50, 50, 50),
        editFg = Style.color(255, 255, 255),
    }
end
--============================================
-- 辅助函数：索引有效性检查
--============================================
--- 检查行索引是否有效
local function isValidRowIndex(tableView, row)
    return row >= 1 and row <= #tableView.rows
end
--- 检查列索引是否有效
local function isValidColIndex(tableView, col)
    return col >= 1 and col <= #tableView.columns
end
--- 检查单元格索引是否有效
local function isValidCellIndex(tableView, row, col)
    return isValidRowIndex(tableView, row) and isValidColIndex(tableView, col)
end
--- 检查是否有有效选择
local function hasValidSelection(tableView)
    return tableView.selectedRow >= 1 and tableView.selectedCol >= 1
end
--============================================
-- 辅助函数：值比较
--============================================
--- 比较两个值用于排序
local function compareValues(valA, valB, ascending)
    -- 处理 nil 值
    if valA == nil and valB == nil then
        return false
    end
    if valA == nil then
        return ascending
    end
    if valB == nil then
        return not ascending
    end

    -- 数字比较
    if type(valA) == "number" and type(valB) == "number" then
        if ascending then
            return valA < valB
        else
            return valA > valB
        end
    end

    -- 字符串比较
    local strA = tostring(valA)
    local strB = tostring(valB)
    if ascending then
        return strA < strB
    else
        return strA > strB
    end
end
--============================================
-- 辅助函数：可见性计算
--============================================
--- 计算表头偏移量
local function getHeaderOffset(tableView)
    return tableView.showHeader and tableView.headerHeight or 0
end
--- 计算内容高度
local function calculateContentHeight(rows, rowHeight)
    return #rows * rowHeight
end
--- 计算最大水平滚动位置
local function calculateMaxScrollX(scrollWidth, width)
    return math.max(0, scrollWidth - width)
end
--- 计算最大垂直滚动位置
local function calculateMaxScrollY(scrollHeight, height)
    return math.max(0, scrollHeight - height)
end
--- 约束滚动值在有效范围内
local function clampScroll(x, y, maxScrollX, maxScrollY)
    local clampedX = math.max(0, math.min(x, maxScrollX))
    local clampedY = math.max(0, math.min(y, maxScrollY))
    return clampedX, clampedY
end
--============================================
-- 辅助函数：单元格定位
--============================================
--- 从Y坐标计算行索引
local function rowFromYCoord(y, headerOffset, scrollY, rowHeight)
    return math.floor((y - headerOffset + scrollY) / rowHeight) + 1
end
--============================================
-- 辅助函数：事件处理
--============================================
--- 创建单元格点击事件处理器
local function createCellClickHandler(tableView)
    return function(event)
        local row, col = tableView:getCellAtPosition(event.pos.x, event.pos.y)
        if row >= 1 and col >= 1 then
            if row ~= tableView.selectedRow or col ~= tableView.selectedCol then
                tableView:selectCell(row, col)
            end
        end
    end
end
--- 创建单元格双击事件处理器
local function createCellDblClickHandler(tableView)
    return function(event)
        local row, col = tableView:getCellAtPosition(event.pos.x, event.pos.y)
        if row < 1 or col < 1 then
            return
        end

        local colDef = tableView.columns[col]
        if colDef and colDef.editable ~= false then
            tableView:startEditing(row, col)
        end
    end
end
--- 创建表头点击事件处理器
local function createHeaderClickHandler(tableView)
    return function(event)
        if not tableView.showHeader then
            return
        end

        local headerBottom = tableView.headerHeight - tableView.scrollY
        if event.pos.y >= headerBottom then
            return
        end

        local col = tableView:getColumnAtPosition(event.pos.x + tableView.scrollX)
        if col < 1 then
            return
        end

        local colDef = tableView.columns[col]
        if colDef and colDef.sortable ~= false then
            tableView:sortByColumn(col)
        end
    end
end
--- 创建鼠标移动事件处理器
local function createMouseMoveHandler(tableView)
    return function(event)
        local row, col = tableView:getCellAtPosition(
            event.pos.x + tableView.scrollX,
            event.pos.y + tableView.scrollY
        )

        if row ~= tableView.hoverRow or col ~= tableView.hoverCol then
            tableView.hoverRow = row
            tableView.hoverCol = col
        end
    end
end
--- 创建滚动事件处理器
local function createScrollHandler(tableView)
    return function(event)
        if event.axis == "x" or event.deltaX then
            tableView:scrollBy(event.deltaX or 0, 0)
        else
            tableView:scrollBy(0, event.deltaY or 1)
        end
    end
end
--============================================
-- 辅助函数：排序
--============================================
--- 复制行数据到原始数据存储
local function copyRowsToOriginal(rows, originalRows)
    for i, row in ipairs(rows) do
        originalRows[i] = row
    end
end
--- 创建排序比较器函数
local function createSortComparator(col, ascending)
    return function(a, b)
        return compareValues(a[col], b[col], ascending)
    end
end
--- 排序数据行
local function sortData(originalRows, col, ascending)
    local sorted = {}
    for i, row in ipairs(originalRows) do
        sorted[i] = row
    end

    table.sort(sorted, createSortComparator(col, ascending))
    return sorted
end
--============================================
-- 辅助函数：可见范围计算
--============================================
--- 计算可见行起始位置
local function calculateVisibleStartRow(scrollY, rowHeight)
    return math.max(1, math.floor(scrollY / rowHeight) + 1)
end
--- 计算可见行数量
local function calculateVisibleRowCount(height, headerOffset, rowHeight)
    return math.ceil((height - headerOffset) / rowHeight) + 1
end
--- 计算可见行结束位置
local function calculateVisibleEndRow(startRow, visibleCount, totalRows)
    return math.min(totalRows, startRow + visibleCount - 1)
end
--- 从列位置计算起始列
local function calculateStartColFromPositions(columnPositions, scrollX)
    local startCol = 1
    for i, pos in ipairs(columnPositions) do
        if pos < scrollX then
            startCol = i + 1
        end
    end
    return startCol
end
--- 计算可见列结束位置
local function calculateEndColFromWidth(columns, startCol, width)
    local endCol = #columns
    local visibleWidth = 0

    for i = startCol, #columns do
        visibleWidth = visibleWidth + columns[i].width
        if visibleWidth > width then
            return i
        end
    end

    return endCol
end
--============================================
-- 主函数：创建表格
--============================================
--- 创建表格
    -- @param options table 配置选项
    -- @return TableView
function _M.new(options)
    options = options or {}

    local table = Base.new()
    setmetatable(table, { __index = _M.TableView })

    -- 基本属性
    table.type = "TableView"
    table.width = options.width or 60
    table.height = options.height or 20

    -- 列定义
    table.columns = options.columns or {
        { title = "列1", width = 20, type = "text", sortable = true },
        { title = "列2", width = 20, type = "text", sortable = true },
        { title = "列3", width = 20, type = "text", sortable = true },
    }

    -- 计算列宽
    table.totalColumnWidth = initializeColumnWidths(table.columns)

    -- 行数据
    table.rows = options.rows or {}
    table.rowHeight = options.rowHeight or 2

    -- 表头
    table.showHeader = options.showHeader ~= false
    table.headerHeight = options.headerHeight or 2

    -- 选择
    table.selectedRow = -1
    table.selectedCol = -1
    table.multiSelect = options.multiSelect or false
    table.selectedCells = {}

    -- 编辑状态
    table.editing = false
    table.editRow = -1
    table.editCol = -1
    table.editValue = ""

    -- 排序
    table.sortColumn = nil
    table.sortAscending = true
    table.originalRows = {}

    -- 滚动
    table.scrollX = 0
    table.scrollY = 0
    table.scrollHeight = 0
    table.scrollWidth = 0
    table.showHorizontalScrollbar = options.showHorizontalScrollbar ~= false
    table.showVerticalScrollbar = options.showVerticalScrollbar ~= false
    table.scrollbarWidth = 2

    -- 颜色配置
    table.colors = createDefaultColors(options)

    -- 状态
    table.flags = {
        visible = true,
        enabled = true,
        focused = false,
    }

    -- 悬停单元格
    table.hoverRow = -1
    table.hoverCol = -1

    -- 可见范围
    table.visibleStartRow = 0
    table.visibleEndRow = 0
    table.visibleStartCol = 0
    table.visibleEndCol = 0

    -- 列位置缓存
    table.columnPositions = {}

    -- 启用事件
    Event.enable_events(table)

    -- 绑定事件
    table:_bindEvents()

    -- 初始化
    table:_updateDimensions()
    table:_updateColumnPositions()

    return table
end
--- TableView 元表
_M.TableView = setmetatable({}, { __index = Base.Widget })
--============================================
-- 事件绑定
--============================================
function _M.TableView:_bindEvents()
    -- 单击事件 - 单元格选择
    Event.on(self, Event.EventType.CLICK, createCellClickHandler(self))

    -- 双击事件 - 进入编辑
    Event.on(self, Event.EventType.CUSTOM .. "_dblclick", createCellDblClickHandler(self))

    -- 单击事件 - 表头排序
    Event.on(self, Event.EventType.CLICK, createHeaderClickHandler(self))

    -- 悬停事件
    Event.on(self, Event.EventType.MOVE, createMouseMoveHandler(self))

    -- 滚动事件
    Event.on(self, Event.EventType.SCROLL, createScrollHandler(self))
end
--============================================
-- 尺寸和位置更新
--============================================
--- 更新尺寸
function _M.TableView:_updateDimensions()
    self.scrollHeight = calculateContentHeight(self.rows, self.rowHeight)
    self.scrollWidth = self.totalColumnWidth
end
--- 更新列位置缓存
function _M.TableView:_updateColumnPositions()
    self.columnPositions = {}
    local x = 0
    for i, col in ipairs(self.columns) do
        self.columnPositions[i] = x
        x = x + col.width
    end
end
--============================================
-- 行管理
--============================================
--- 添加行
    -- @param rowData table 行数据
    -- @return number 行索引
function _M.TableView:addRow(rowData)
    table.insert(self.rows, rowData)
    self:_updateDimensions()
    return #self.rows
end
--- 插入行
    -- @param index number 位置
    -- @param rowData table 行数据
function _M.TableView:insertRow(index, rowData)
    table.insert(self.rows, index, rowData)
    self:_updateDimensions()
end
--- 删除行
    -- @param index number 位置
function _M.TableView:removeRow(index)
    -- Guard: 检查索引有效性
    if index < 1 or index > #self.rows then
        return
    end

    table.remove(self.rows, index)

    -- 调整选择
    if self.selectedRow == index then
        self.selectedRow = -1
    elseif self.selectedRow > index then
        self.selectedRow = self.selectedRow - 1
    end

    self:_updateDimensions()
end
--- 清空表格
function _M.TableView:clear()
    self.rows = {}
    self.selectedRow = -1
    self.selectedCol = -1
    self.scrollX = 0
    self.scrollY = 0
    self:_updateDimensions()
end
--- 设置行数据
    -- @param rows table 行数据列表
function _M.TableView:setRows(rows)
    self.rows = rows or {}
    self.selectedRow = -1
    self.selectedCol = -1
    self.scrollX = 0
    self.scrollY = 0
    self:_updateDimensions()
end
--- 获取行数据
    -- @return table
function _M.TableView:getRows()
    return self.rows
end
--- 获取行
    -- @param index number 行索引
    -- @return table|nil
function _M.TableView:getRow(index)
    -- Guard: 检查索引有效性
    if index < 1 or index > #self.rows then
        return nil
    end
    return self.rows[index]
end
--- 更新行
    -- @param index number 行索引
    -- @param rowData table 行数据
function _M.TableView:updateRow(index, rowData)
    -- Guard: 检查索引有效性
    if index < 1 or index > #self.rows then
        return
    end
    self.rows[index] = rowData
end
--============================================
-- 列管理
--============================================
--- 添加列
    -- @param colDef table 列定义
function _M.TableView:addColumn(colDef)
    colDef.width = colDef.width or 20
    colDef.minWidth = colDef.minWidth or 5
    table.insert(self.columns, colDef)
    self.totalColumnWidth = self.totalColumnWidth + colDef.width
    self:_updateColumnPositions()
    self:_updateDimensions()
end
--- 删除列
    -- @param index number 列索引
function _M.TableView:removeColumn(index)
    -- Guard: 检查索引有效性
    if index < 1 or index > #self.columns then
        return
    end

    local col = table.remove(self.columns, index)
    self.totalColumnWidth = self.totalColumnWidth - col.width
    self:_updateColumnPositions()
    self:_updateDimensions()
end
--- 更新列定义
    -- @param index number 列索引
    -- @param colDef table 列定义
function _M.TableView:updateColumn(index, colDef)
    -- Guard: 检查索引有效性
    if index < 1 or index > #self.columns then
        return
    end

    local oldWidth = self.columns[index].width
    self.columns[index] = colDef
    colDef.width = colDef.width or oldWidth
    colDef.minWidth = colDef.minWidth or 5
    self.totalColumnWidth = self.totalColumnWidth - oldWidth + colDef.width
    self:_updateColumnPositions()
    self:_updateDimensions()
end
--============================================
-- 选择管理
--============================================
--- 选择单元格
    -- @param row number 行索引
    -- @param col number 列索引
function _M.TableView:selectCell(row, col)
    local oldRow = self.selectedRow
    local oldCol = self.selectedCol

    self.selectedRow = row
    self.selectedCol = col

    -- 触发事件
    Event.emit(self, Event.EventType.SELECTION_CHANGED, {
        oldRow = oldRow,
        oldCol = oldCol,
        newRow = row,
        newCol = col,
    })
end
--- 选择行
    -- @param row number 行索引
function _M.TableView:selectRow(row)
    self:selectCell(row, 1)
    self.selectedCol = -1
end
--- 获取选中的单元格数据
    -- @return any, number, number
function _M.TableView:getSelectedCell()
    -- Guard: 检查选择有效性
    if not hasValidSelection(self) then
        return nil, -1, -1
    end

    local row = self.rows[self.selectedRow]
    -- Guard: 检查行数据存在
    if not row then
        return nil, -1, -1
    end

    return row[self.selectedCol], self.selectedRow, self.selectedCol
end
--============================================
-- 编辑
--============================================
--- 开始编辑单元格
    -- @param row number 行索引
    -- @param col number 列索引
function _M.TableView:startEditing(row, col)
    -- Guard: 检查单元格有效性
    if not isValidCellIndex(self, row, col) then
        return
    end

    self.editing = true
    self.editRow = row
    self.editCol = col
    self.editValue = self.rows[row][col] or ""

    -- 触发编辑开始事件
    Event.emit(self, Event.EventType.CUSTOM .. "_edit_start", {
        row = row,
        col = col,
        value = self.editValue,
    })
end
--- 停止编辑
    -- @param save boolean 是否保存更改
function _M.TableView:stopEditing(save)
    -- Guard: 检查是否正在编辑
    if not self.editing then
        return
    end

    local oldValue = self.rows[self.editRow][self.editCol]
    local newValue = self.editValue

    -- 保存更改
    if save and newValue ~= oldValue then
        self.rows[self.editRow][self.editCol] = newValue

        -- 触发值改变事件
        Event.emit(self, Event.EventType.VALUE_CHANGED, {
            row = self.editRow,
            col = self.editCol,
            oldValue = oldValue,
            newValue = newValue,
        })
    end

    -- 重置编辑状态
    self.editing = false
    self.editRow = -1
    self.editCol = -1
    self.editValue = ""

    -- 触发编辑结束事件
    Event.emit(self, Event.EventType.CUSTOM .. "_edit_end", {
        saved = save,
    })
end
--============================================
-- 排序
--============================================
--- 按列排序
    -- @param col number 列索引
function _M.TableView:sortByColumn(col)
    -- Guard: 检查列索引有效性
    if not isValidColIndex(self, col) then
        return
    end

    local colDef = self.columns[col]
    -- Guard: 检查列是否可排序
    if colDef.sortable == false then
        return
    end

    -- 切换排序方向
    if self.sortColumn == col then
        self.sortAscending = not self.sortAscending
    else
        self.sortColumn = col
        self.sortAscending = true
    end

    -- 保存原始数据
    if #self.originalRows == 0 then
        copyRowsToOriginal(self.rows, self.originalRows)
    end

    -- 执行排序
    self.rows = sortData(self.originalRows, col, self.sortAscending)

    -- 触发排序事件
    Event.emit(self, Event.EventType.CUSTOM .. "_sorted", {
        column = col,
        ascending = self.sortAscending,
    })
end
--- 取消排序，恢复原始顺序
function _M.TableView:clearSort()
    -- Guard: 检查是否有原始数据
    if #self.originalRows > 0 then
        self.rows = self.originalRows
        self.originalRows = {}
    end

    self.sortColumn = nil
    self.sortAscending = true
end
--============================================
-- 位置计算
--============================================
--- 获取指定位置的单元格
    -- @param x number X坐标
    -- @param y number Y坐标
    -- @return number row, number col
function _M.TableView:getCellAtPosition(x, y)
    -- 计算行
    local headerOffset = getHeaderOffset(self)
    local row = rowFromYCoord(y, headerOffset, self.scrollY, self.rowHeight)

    -- 计算列
    local col = self:getColumnAtPosition(x)

    -- 边界检查
    if row < 1 or row > #self.rows then
        row = -1
    end
    if col < 1 or col > #self.columns then
        col = -1
    end

    return row, col
end
--- 获取指定X坐标的列
    -- @param x number X坐标
    -- @return number 列索引
function _M.TableView:getColumnAtPosition(x)
    for i, pos in ipairs(self.columnPositions) do
        local col = self.columns[i]
        if x >= pos and x < pos + col.width then
            return i
        end
    end
    return -1
end
--- 获取单元格的边界
    -- @param row number 行索引
    -- @param col number 列索引
    -- @return number x, number y, number width, number height
function _M.TableView:getCellBounds(row, col)
    -- Guard: 检查参数有效性
    if row < 1 or col < 1 then
        return 0, 0, 0, 0
    end

    local headerOffset = getHeaderOffset(self)

    local x = self.columnPositions[col] - self.scrollX
    local y = headerOffset + (row - 1) * self.rowHeight - self.scrollY
    local width = self.columns[col].width
    local height = self.rowHeight

    return x, y, width, height
end
--============================================
-- 滚动
--============================================
--- 滚动到指定单元格
    -- @param row number 行索引
    -- @param col number 列索引
function _M.TableView:scrollToCell(row, col)
    -- 垂直滚动到行
    if isValidRowIndex(self, row) then
        local targetY = (row - 1) * self.rowHeight - self.height // 2
        self:scrollTo(0, targetY)
    end

    -- 水平滚动到列
    if isValidColIndex(self, col) then
        local targetX = self.columnPositions[col] - self.width // 2
        self:scrollTo(targetX, self.scrollY)
    end
end
--- 滚动到位置
    -- @param x number X坐标
    -- @param y number Y坐标
function _M.TableView:scrollTo(x, y)
    local maxScrollX = calculateMaxScrollX(self.scrollWidth, self.width)
    local maxScrollY = calculateMaxScrollY(self.scrollHeight, self.height)

    self.scrollX, self.scrollY = clampScroll(x, y, maxScrollX, maxScrollY)
end
--- 滚动
    -- @param dx number X方向
    -- @param dy number Y方向
function _M.TableView:scrollBy(dx, dy)
    self:scrollTo(self.scrollX + dx, self.scrollY + dy)
end
--============================================
-- 渲染相关方法
--============================================
--- 获取可见行范围
    -- @return number startRow, number endRow
function _M.TableView:getVisibleRowRange()
    local headerOffset = getHeaderOffset(self)

    local startRow = calculateVisibleStartRow(self.scrollY, self.rowHeight)
    local visibleCount = calculateVisibleRowCount(self.height, headerOffset, self.rowHeight)
    local endRow = calculateVisibleEndRow(startRow, visibleCount, #self.rows)

    return startRow, endRow
end
--- 获取可见列范围
    -- @return number startCol, number endCol
function _M.TableView:getVisibleColRange()
    local startCol = calculateStartColFromPositions(self.columnPositions, self.scrollX)
    local endCol = calculateEndColFromWidth(self.columns, startCol, self.width)

    return startCol, endCol
end
--- 获取单元格渲染信息
    -- @param row number 行索引
    -- @param col number 列索引
    -- @return table 渲染信息
function _M.TableView:getCellRenderInfo(row, col)
    local x, y, width, height = self:getCellBounds(row, col)
    local colDef = self.columns[col]

    return {
        x = x,
        y = y,
        width = width,
        height = height,
        value = self.rows[row] and self.rows[row][col] or "",
        column = colDef,
        isSelected = (row == self.selectedRow),
        isHovered = (row == self.hoverRow and col == self.hoverCol),
        isEditing = (self.editing and row == self.editRow and col == self.editCol),
    }
end
return _M
