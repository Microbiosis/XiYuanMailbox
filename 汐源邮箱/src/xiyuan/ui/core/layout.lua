--[[
    GUI Layout Engine
    GUI 布局引擎

    Inspired by lua-lwtk's two-phase layout (measure + layout)
    借鉴 lua-lwtk 的两阶段布局（测量+布局）
    Supports Flex, Grid, Box layout
    支持 Flex、Grid、Box 布局
]]
local _M = {}
-- 引入样式常量
local Style = require("xiyuan.ui.core.style")
--============================================
-- 布局常量
--============================================
-- 布局模式
_M.LayoutMode = {
    EXACTLY = 0x10000000,      -- 固定尺寸
    AT_MOST = 0x20000000,       -- 最大尺寸约束
    UNSPECIFIED = 0x00000000,   -- 无约束
}
-- 布局类型
_M.LayoutType = {
    FLEX = "flex",
    BLOCK = "block",
    GRID = "grid",
    BOX = "box",
}
-- Flex 主轴方向
_M.FlexDirection = Style.FlexDirection
-- Flex 换行方式
_M.FlexWrap = Style.FlexWrap
-- 主轴对齐
_M.JustifyContent = Style.JustifyContent
-- 交叉轴对齐
_M.AlignItems = Style.AlignItems
-- Grid 轨道类型
_M.GridTrack = {
    FIXED = "fixed",
    AUTO = "auto",
    FR = "fr",
    MINMAX = "minmax",
}
--============================================
-- 布局规格 (LayoutSpec)
--============================================
--[[
    创建布局规格
    @param width_hint number 宽度提示
    @param height_hint number 高度提示
    @param width_mode number 宽度模式
    @param height_mode number 高度模式
    @return table 布局规格
]]
function _M.new_spec(width_hint, height_hint, width_mode, height_mode)
    return {
        widthHint = width_hint or 0,
        heightHint = height_hint or 0,
        widthMode = width_mode or _M.LayoutMode.UNSPECIFIED,
        heightMode = height_mode or _M.LayoutMode.UNSPECIFIED,
    }
end
--[[
    从模式位中提取宽度模式
    @param spec number 布局规格值
    @return number 宽度模式
]]
function _M.get_width_mode(spec)
    return spec & 0xF0000000
end
--[[
    从模式位中提取高度模式
    @param spec number 布局规格值
    @return number 高度模式
]]
function _M.get_height_mode(spec)
    return spec & 0x0F000000
end
--============================================
-- 测量结果 (MeasureSpec)
--============================================
_M.MeasureResult = {
    -- 尺寸约束
    minWidth = 0,
    minHeight = 0,
    maxWidth = math.huge,
    maxHeight = math.huge,

    -- 实际测量尺寸
    measuredWidth = 0,
    measuredHeight = 0,

    -- 边距
    marginTop = 0,
    marginRight = 0,
    marginBottom = 0,
    marginLeft = 0,
}
--============================================
-- 布局上下文
--============================================
local LayoutContext = {}
LayoutContext.__index = LayoutContext
--[[
    创建布局上下文
    @param container table 容器组件
    @return LayoutContext
]]
function LayoutContext.new(container)
    local ctx = setmetatable({
        container = container,

        -- 容器尺寸
        containerWidth = container.width or 0,
        containerHeight = container.height or 0,

        -- 内容区域尺寸（减去内边距）
        contentWidth = 0,
        contentHeight = 0,

        -- 内边距
        paddingLeft = container.padding.left or 0,
        paddingRight = container.padding.right or 0,
        paddingTop = container.padding.top or 0,
        paddingBottom = container.padding.bottom or 0,

        -- 可用空间
        availableWidth = 0,
        availableHeight = 0,

        -- 当前游标位置
        cursorX = 0,
        cursorY = 0,

        -- 行信息
        currentLine = nil,
        lines = {},

        -- 测量缓存
        measureCache = {},
    }, LayoutContext)

    -- 计算内容区域
    ctx.contentWidth = ctx.containerWidth - ctx.paddingLeft - ctx.paddingRight
    ctx.contentHeight = ctx.containerHeight - ctx.paddingTop - ctx.paddingBottom
    ctx.availableWidth = ctx.contentWidth
    ctx.availableHeight = ctx.contentHeight

    return ctx
end
--[[
    获取可用宽度
    @return number
]]
function LayoutContext:getAvailableWidth()
    return self.availableWidth
end
--[[
    获取可用高度
    @return number
]]
function LayoutContext:getAvailableHeight()
    return self.availableHeight
end
--============================================
-- 辅助函数：百分比解析
--============================================
--[[
    解析百分比字符串
    @param value string|number 可能的百分比字符串
    @param base number 基准值
    @return number|nil 解析后的数值，未解析成功返回nil
]]
local function parse_percent(value, base)
    if type(value) ~= "string" then
        return nil
    end
    local percent = tonumber(value:match("(%d+)%%"))
    if percent then
        return base * percent / 100
    end
    return nil
end
--[[
    尝试解析数值或百分比
    @param value string|number 数值或百分比字符串
    @param base number 百分比计算的基准值
    @param fallback number 默认值
    @return number 解析后的数值
]]
local function resolve_value(value, base, fallback)
    local percent_result = parse_percent(value, base)
    if percent_result then
        return percent_result
    end
    return tonumber(value) or fallback
end
--============================================
-- 辅助函数：边距解析
--============================================
--[[
    解析边距值
    @param style table 样式表
    @param key string 边距键名
    @return number 边距值
]]
local function get_margin(style, key)
    return style[key] or style.margin or 0
end
--============================================
-- 测量阶段
--============================================
--[[
    测量组件树
    @param widget table 根组件
    @param spec table 根布局规格
]]
function _M.measure(widget, spec)
    -- 测量自身
    local measure = widget:measureSelf(spec)

    -- 测量子组件
    if not widget.children then
        return measure
    end

    for _, child in ipairs(widget.children) do
        if child.flags.visible then
            local childSpec = child.layoutSpec or _M.new_spec()
            _M.measure(child, childSpec)
        end
    end

    return measure
end
--[[
    测量子组件
    @param child table 子组件
    @param spec table 布局规格
    @param parentSpec table 父布局规格
]]
function _M.measureChild(child, _, parentSpec)
    -- 派生布局规格
    local childSpec = _M.deriveSpec(parentSpec, child)
    child.layoutSpec = childSpec

    -- 执行测量
    return _M.measure(child, childSpec)
end
--[[
    从父规格派生子规格
    @param parentSpec table 父规格
    @param child table 子组件
    @return table 子规格
]]
function _M.deriveSpec(parentSpec, child)
    local childLayout = child.style or {}
    local isWidthWrap = childLayout.width == "wrap" or childLayout.width == "wrap_content"
    local isHeightWrap = childLayout.height == "wrap" or childLayout.height == "wrap_content"

    -- 计算宽度
    local widthHint, widthMode
    if isWidthWrap then
        widthMode = _M.LayoutMode.AT_MOST
        widthHint = parentSpec.widthHint
    else
        widthHint = child.width or parentSpec.widthHint
        widthMode = parentSpec.widthMode
    end

    -- 计算高度
    local heightHint, heightMode
    if isHeightWrap then
        heightMode = _M.LayoutMode.AT_MOST
        heightHint = parentSpec.heightHint
    else
        heightHint = child.height or parentSpec.heightHint
        heightMode = parentSpec.heightMode
    end

    return _M.new_spec(widthHint, heightHint, widthMode, heightMode)
end
--============================================
-- 布局阶段
--============================================
--[[
    执行布局
    @param widget table 根组件
    @param left number 左边界
    @param top number 上边界
    @param right number 右边界
    @param bottom number 下边界
]]
function _M.layout(widget, left, top, right, bottom)
    -- 清除布局缓存
    widget.needs_layout = false

    -- 设置自身边界
    widget:setFrame(left, top, right, bottom)

    -- 布局子组件
    if widget.children then
        for _, child in ipairs(widget.children) do
            if child.flags.visible then
                _M.layoutChild(widget, child)
            end
        end
    end

    -- 触发布局完成事件
    if widget.onLayout then
        widget:onLayout()
    end
end
--[[
    布局单个子组件
    @param parent table 父组件
    @param child table 子组件
]]
function _M.layoutChild(parent, child)
    if not child or not child.flags.visible then return end

    -- 计算子组件边界
    local bounds = _M.computeChildBounds(parent, child)

    -- 跳过无尺寸的子组件
    if bounds.width <= 0 or bounds.height <= 0 then return end

    -- 执行布局
    _M.layout(child, bounds.left, bounds.top, bounds.right, bounds.bottom)
end
--[[
    计算子组件边界
    @param parent table 父组件
    @param child table 子组件
    @return table {left, top, right, bottom}
]]
function _M.computeChildBounds(parent, child)
    local style = child.style or {}

    -- 获取外边距
    local marginLeft = get_margin(style, "marginLeft")
    local marginTop = get_margin(style, "marginTop")

    -- 获取子组件尺寸
    local childWidth = child.width or 100
    local childHeight = child.height or 30

    -- 计算位置（默认为流式布局）
    local left, top
    local layoutType = parent.style.flexDirection or Style.FlexDirection.ROW

    if layoutType == Style.FlexDirection.ROW then
        left = parent.x + parent.padding.left + marginLeft
        top = parent.y + parent.padding.top + marginTop
    else
        left = parent.padding.left + marginLeft
        top = parent.padding.top + marginTop
    end

    return {
        left = left,
        top = top,
        right = left + childWidth,
        bottom = top + childHeight
    }
end
--============================================
-- Flex 布局辅助函数
--============================================
--[[
    判断是否为水平方向
    @param direction number 方向值
    @return boolean
]]
local function is_horizontal_direction(direction)
    return direction == Style.FlexDirection.ROW or direction == Style.FlexDirection.ROW_REVERSE
end
--[[
    计算 flexBasis 值
    @param flexBasis string|number flexBasis 值
    @param defaultWidth number 默认宽度
    @param availableWidth number 可用宽度
    @return number 计算后的 flexBasis
]]
local function compute_flex_basis(flexBasis, defaultWidth, availableWidth)
    if flexBasis == "auto" then
        return defaultWidth
    end

    local percent_result = parse_percent(flexBasis, availableWidth)
    if percent_result then
        return percent_result
    end

    return tonumber(flexBasis) or defaultWidth
end
--[[
    计算子项的布局属性
    @param child table 子项
    @param style table 样式
    @param ctx LayoutContext 上下文
    @return table 布局属性
]]
function _M.computeChildLayout(child, style, ctx)
    local width = resolve_value(child.width, ctx.availableWidth, 100)
    local height = resolve_value(child.height, ctx.availableHeight, 30)
    local flexBasis = compute_flex_basis(style.flexBasis or "auto", width, ctx.availableWidth)

    local layout = {
        -- 尺寸
        width = width,
        height = height,

        -- Flex 属性
        flexGrow = style.flexGrow or 0,
        flexShrink = style.flexShrink or 1,
        flexBasis = flexBasis,

        -- 最小/最大尺寸
        minWidth = style.minWidth or 0,
        minHeight = style.minHeight or 0,
        maxWidth = style.maxWidth or math.huge,
        maxHeight = style.maxHeight or math.huge,

        -- 边距
        marginLeft = get_margin(style, "marginLeft"),
        marginRight = get_margin(style, "marginRight"),
        marginTop = get_margin(style, "marginTop"),
        marginBottom = get_margin(style, "marginBottom"),

        -- 测量结果
        measuredWidth = 0,
        measuredHeight = 0,
    }

    return layout
end
--[[
    计算主轴对齐偏移
    @param justify number 对齐方式
    @param remainingSpace number 剩余空间
    @param itemCount number 子项数量
    @return number 偏移量
]]
local function compute_justify_offset(justify, remainingSpace, itemCount)
    if justify == Style.JustifyContent.CENTER then
        return remainingSpace / 2
    elseif justify == Style.JustifyContent.FLEX_END then
        return remainingSpace
    elseif justify == Style.JustifyContent.SPACE_AROUND then
        return remainingSpace / (itemCount + 1) / 2
    end
    return 0  -- FLEX_START 和 SPACE_BETWEEN
end
--[[
    计算交叉轴偏移
    @param alignItems number 对齐方式
    @param lineHeight number 行高
    @param itemHeight number 子项高度
    @param marginTop number 上边距
    @param marginBottom number 下边距
    @return number 偏移量
]]
local function compute_align_offset(alignItems, lineHeight, itemHeight, marginTop, marginBottom)
    if alignItems == Style.AlignItems.CENTER then
        return (lineHeight - itemHeight - marginTop - marginBottom) / 2
    elseif alignItems == Style.AlignItems.FLEX_END then
        return lineHeight - itemHeight - marginTop - marginBottom
    end
    return 0  -- STRETCH 和 FLEX_START
end
--[[
    计算 flexGrow 分配后的宽度
    @param baseWidth number 基础宽度
    @param flexGrow number flexGrow 值
    @param totalFlexGrow number 总 flexGrow 值
    @param remainingSpace number 剩余空间
    @return number 分配后的宽度
]]
local function compute_grown_width(baseWidth, flexGrow, totalFlexGrow, remainingSpace)
    if flexGrow > 0 and totalFlexGrow > 0 then
        return baseWidth + remainingSpace * flexGrow / totalFlexGrow
    end
    return baseWidth
end
--============================================
-- Flex 布局
--============================================
--[[
    Flex 布局算法
    @param widget table 容器组件
]]
function _M.flex_layout(widget)
    local ctx = LayoutContext.new(widget)

    -- 获取布局属性
    local direction = widget.style.flexDirection or Style.FlexDirection.ROW
    local wrap = widget.style.flexWrap or Style.FlexWrap.NOWRAP
    local justify = widget.style.justifyContent or Style.JustifyContent.FLEX_START
    local alignItems = widget.style.alignItems or Style.AlignItems.STRETCH
    local gap = widget.style.gap or 0

    -- 可用宽度
    ctx.availableWidth = ctx.contentWidth
    ctx.availableHeight = ctx.contentHeight

    -- 收集需要布局的子项
    local children = {}
    for _, child in ipairs(widget.children) do
        if child.flags.visible then
            local childStyle = child.style or {}
            table.insert(children, {
                widget = child,
                layout = _M.computeChildLayout(child, childStyle, ctx)
            })
        end
    end

    if #children == 0 then return end

    -- 根据方向进行布局
    if is_horizontal_direction(direction) then
        _M.flex_row_layout(ctx, children, direction, wrap, justify, alignItems, gap)
    else
        _M.flex_column_layout(ctx, children, direction, justify, alignItems, gap)
    end
end
--[[
    判断是否需要换行
    @param wrap number 换行模式
    @param cursorX number 当前X坐标
    @param itemWidth number 子项宽度
    @param containerWidth number 容器宽度
    @param paddingRight number 右侧内边距
    @return boolean
]]
local function needs_line_wrap(wrap, cursorX, itemWidth, containerWidth, paddingRight)
    return wrap ~= Style.FlexWrap.NOWRAP and cursorX + itemWidth > containerWidth - paddingRight
end
--[[
    Flex 行布局
    @param ctx LayoutContext
    @param children table 子项列表
    @param direction number 方向
    @param wrap number 换行
    @param justify number 主轴对齐
    @param alignItems number 交叉轴对齐
    @param gap number 间距
]]
function _M.flex_row_layout(ctx, children, _, wrap, justify, alignItems, gap)
    local cursorX = ctx.paddingLeft
    local cursorY = ctx.paddingTop
    local lineHeight = 0
    local lineStart = 1

    for i, item in ipairs(children) do
        local layout = item.layout
        local itemWidth = layout.width + layout.marginLeft + layout.marginRight

        -- 处理换行
        if needs_line_wrap(wrap, cursorX, itemWidth, ctx.containerWidth, ctx.paddingRight) then
            -- 布局当前行
            _M.layout_flex_line(ctx, children, lineStart, i - 1, justify, alignItems, lineHeight, gap)

            -- 换行
            cursorX = ctx.paddingLeft
            cursorY = cursorY + lineHeight + gap
            lineHeight = 0
            lineStart = i
        end

        -- 更新行高
        lineHeight = math.max(lineHeight, layout.height + layout.marginTop + layout.marginBottom)
        cursorX = cursorX + itemWidth + gap
    end

    -- 布局最后一行
    if lineStart <= #children then
        _M.layout_flex_line(ctx, children, lineStart, #children, justify, alignItems, lineHeight, gap)
    end
end
--[[
    计算列布局的Y坐标偏移
    @param alignItems number 对齐方式
    @param contentHeight number 内容高度
    @param containerHeight number 容器高度
    @return number 偏移量
]]
local function compute_column_align_offset(alignItems, contentHeight, containerHeight)
    if alignItems == Style.AlignItems.CENTER then
        return (contentHeight - containerHeight) / 2
    elseif alignItems == Style.AlignItems.FLEX_END then
        return contentHeight - containerHeight
    end
    return 0
end
--[[
    Flex 列布局
]]
function _M.flex_column_layout(ctx, children, _, _, alignItems, gap)
    local cursorY = ctx.paddingTop
    local columnWidth = 0

    -- 第一遍：计算最大列宽
    for _, item in ipairs(children) do
        local layout = item.layout
        local itemHeight = layout.height + layout.marginTop + layout.marginBottom
        columnWidth = math.max(columnWidth, layout.width + layout.marginLeft + layout.marginRight)
        cursorY = cursorY + itemHeight + gap
    end

    -- 计算对齐偏移
    local alignOffsetY = compute_column_align_offset(alignItems, ctx.contentHeight, ctx.containerHeight)

    -- 第二遍：布局子项
    cursorY = ctx.paddingTop
    for _, item in ipairs(children) do
        local child = item.widget
        local layout = item.layout

        local x = ctx.paddingLeft + layout.marginLeft
        local y = cursorY + layout.marginTop + alignOffsetY
        local w = layout.width
        local h = layout.height

        _M.layout(child, x, y, x + w, y + h)
        cursorY = cursorY + layout.height + layout.marginTop + layout.marginBottom + gap
    end
end
--[[
    布局 Flex 行
]]
function _M.layout_flex_line(ctx, children, startIdx, endIdx, justify, alignItems, lineHeight, gap)
    -- 计算总宽度和 flexGrow
    local totalFlexGrow = 0
    local totalItemWidth = 0
    local itemCount = endIdx - startIdx + 1

    for i = startIdx, endIdx do
        local layout = children[i].layout
        totalItemWidth = totalItemWidth + layout.width + layout.marginLeft + layout.marginRight
        totalFlexGrow = totalFlexGrow + layout.flexGrow
    end

    -- 计算剩余空间
    local availableWidth = ctx.containerWidth - ctx.paddingLeft - ctx.paddingRight
    local remainingSpace = math.max(0, availableWidth - totalItemWidth - gap * (itemCount - 1))

    -- 计算主轴对齐偏移
    local offsetX = compute_justify_offset(justify, remainingSpace, itemCount)

    -- 布局子项
    local cursorX = ctx.paddingLeft + offsetX

    for i = startIdx, endIdx do
        local child = children[i].widget
        local layout = children[i].layout

        -- 计算 flexGrow 分配后的宽度
        local itemWidth = compute_grown_width(layout.width, layout.flexGrow, totalFlexGrow, remainingSpace)
        local itemHeight = layout.height

        -- 计算交叉轴偏移
        local offsetY = compute_align_offset(alignItems, lineHeight, layout.height,
            layout.marginTop, layout.marginBottom)

        local x = cursorX + layout.marginLeft
        local y = ctx.paddingTop + layout.marginTop + offsetY

        _M.layout(child, x, y, x + itemWidth, y + itemHeight)

        cursorX = cursorX + itemWidth + layout.marginLeft + layout.marginRight + gap
    end
end
--============================================
-- 布局缓存
--============================================
-- 使用弱表存储缓存
local layoutCache = setmetatable({}, { __mode = "v" })
--[[
    生成缓存键
    @param spec table 布局规格
    @return string 缓存键
]]
local function make_cache_key(spec)
    return spec.widthHint .. ":" .. spec.heightHint
end
--[[
    获取布局缓存
    @param widget table 组件
    @param spec table 布局规格
    @return table|nil 缓存的布局结果
]]
function _M.getLayoutCache(widget, spec)
    local cache = layoutCache[widget.id]
    if not cache then
        return nil
    end
    return cache[make_cache_key(spec)]
end
--[[
    设置布局缓存
    @param widget table 组件
    @param spec table 布局规格
    @param result table 布局结果
]]
function _M.setLayoutCache(widget, spec, result)
    local key = widget.id
    if not layoutCache[key] then
        layoutCache[key] = {}
    end
    layoutCache[key][make_cache_key(spec)] = result
end
--[[
    清除布局缓存
    @param widget table 组件
]]
function _M.invalidateLayoutCache(widget)
    layoutCache[widget.id] = nil
end
--============================================
-- 导出
--============================================
_M.LayoutContext = LayoutContext
return _M
