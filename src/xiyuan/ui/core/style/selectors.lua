--[[
    Style Selectors and Matching
    样式选择器和匹配模块

    @version 1.1.0
]]
local _M = {}
--============================================
-- 样式常量
--============================================
-- Flex 方向
_M.FlexDirection = {
    ROW = "row",
    ROW_REVERSE = "row-reverse",
    COLUMN = "column",
    COLUMN_REVERSE = "column-reverse",
}
-- Flex 换行
_M.FlexWrap = {
    NOWRAP = "nowrap",
    WRAP = "wrap",
    WRAP_REVERSE = "wrap-reverse",
}
-- 主轴对齐
_M.JustifyContent = {
    FLEX_START = "flex-start",
    FLEX_END = "flex-end",
    CENTER = "center",
    SPACE_BETWEEN = "space-between",
    SPACE_AROUND = "space-around",
    SPACE_EVENLY = "space-evenly",
}
-- 交叉轴对齐
_M.AlignItems = {
    FLEX_START = "flex-start",
    FLEX_END = "flex-end",
    CENTER = "center",
    STRETCH = "stretch",
    BASELINE = "baseline",
}
-- 文本对齐
_M.TextAlign = {
    LEFT = "left",
    RIGHT = "right",
    CENTER = "center",
    JUSTIFY = "justify",
}
-- 显示类型
_M.Display = {
    NONE = "none",
    BLOCK = "block",
    INLINE = "inline",
    FLEX = "flex",
    INLINE_FLEX = "inline-flex",
}
-- 定位类型
_M.Position = {
    STATIC = "static",
    RELATIVE = "relative",
    ABSOLUTE = "absolute",
    FIXED = "fixed",
}
--============================================
-- 样式规则
--============================================
--[[
    创建样式规则
    @param selector string 选择器
    @param declarations table 声明表
    @return table 样式规则
]]
function _M.rule(selector, declarations)
    return {
        selector = selector,
        declarations = declarations,
        specificity = _M.compute_specificity(selector)
    }
end
--[[
    计算选择器优先级
    @param selector string 选择器
    @return number 优先级
]]
function _M.compute_specificity(selector)
    local specificity = { 0, 0, 0 }

    -- ID 选择器 (#xxx)
    local idCount = select(2, selector:gsub("#", ""))
    specificity[1] = idCount

    -- 类选择器 (.xxx)
    local classCount = select(2, selector:gsub("%.[%w-]+", ""))
    -- 伪类选择器 (:hover)
    local pseudoClassCount = select(2, selector:gsub(":%w+", ""))
    specificity[2] = classCount + pseudoClassCount

    -- 元素选择器
    local elementCount = select(2, selector:gsub("[%w-]+", ""))
    specificity[3] = elementCount

    return specificity
end
--============================================
-- 选择器索引工具函数
--============================================
-- 从选择器提取ID
local function extractIdFromSelector(selector)
    if not selector:find("#") then return nil end
    return selector:match("#([%w-]+)")
end
-- 从选择器提取所有类名
local function extractClassesFromSelector(selector)
    if not selector:find("%.") then return {} end
    local classes = {}
    for class in selector:gmatch("%.([%w-]+)") do
        table.insert(classes, class)
    end
    return classes
end
-- 从选择器提取类型
local function extractTypeFromSelector(selector)
    if selector:match("^[%w-]+$") then
        return selector:match("^([%w-]+)")
    elseif selector:find("^[%w-]+") then
        return selector:match("^([%w-]+)")
    end
    return nil
end
-- 从选择器提取伪类
local function extractPseudosFromSelector(selector)
    if not selector:find(":") then return {} end
    local pseudos = {}
    for pseudo in selector:gmatch(":(%w+)") do
        table.insert(pseudos, pseudo)
    end
    return pseudos
end
_M.extractIdFromSelector = extractIdFromSelector
_M.extractClassesFromSelector = extractClassesFromSelector
_M.extractTypeFromSelector = extractTypeFromSelector
_M.extractPseudosFromSelector = extractPseudosFromSelector
--============================================
-- 样式表
--============================================
local Stylesheet = {}
Stylesheet.__index = Stylesheet
--[[
    创建样式表
    @return Stylesheet
]]
function _M.new_stylesheet()
    return setmetatable({
        rules = {},
        byType = {},
        byClass = {},
        byId = {},
        byPseudo = {},
    }, Stylesheet)
end
--============================================
-- 选择器索引工具函数
--============================================
--[[
    添加规则到样式表
    @param rule table 样式规则
]]
function Stylesheet:addRule(rule)
    table.insert(self.rules, rule)

    local selector = rule.selector

    -- ID 选择器
    local id = extractIdFromSelector(selector)
    if id then
        self.byId[id] = self.byId[id] or {}
        table.insert(self.byId[id], rule)
    end

    -- 类选择器
    local classes = extractClassesFromSelector(selector)
    for _, class in ipairs(classes) do
        self.byClass[class] = self.byClass[class] or {}
        table.insert(self.byClass[class], rule)
    end

    -- 类型选择器
    local type = extractTypeFromSelector(selector)
    if type then
        self.byType[type] = self.byType[type] or {}
        table.insert(self.byType[type], rule)
    end

    -- 伪类选择器
    local pseudos = extractPseudosFromSelector(selector)
    for _, pseudo in ipairs(pseudos) do
        self.byPseudo[pseudo] = self.byPseudo[pseudo] or {}
        table.insert(self.byPseudo[pseudo], rule)
    end
end
--[[
    添加规则（快捷方法）
    @param selector string 选择器
    @param declarations table 声明
]]
function Stylesheet:rule(selector, declarations)
    self:addRule(_M.rule(selector, declarations))
end
--============================================
-- 规则排序比较函数
--============================================
local function compareSpecificity(a, b)
    for i = 1, 3 do
        if a.specificity[i] ~= b.specificity[i] then
            return a.specificity[i] > b.specificity[i]
        end
    end
    return false
end
--============================================
-- 伪类检查辅助函数
--============================================
-- 检查元素是否匹配伪类
local function checkPseudoClass(selector, element)
    if selector:find(":hover") and not element.flags.hover then return false end
    if selector:find(":focus") and not element.flags.focused then return false end
    if selector:find(":disabled") and not element.flags.disabled then return false end
    return true
end
--[[
    查询匹配的规则
    @param element table 元素
    @return table 匹配的规则列表（已排序）
]]
function Stylesheet:matchRules(element)
    local matched = {}

    for _, rule in ipairs(self.rules) do
        if self:_matches(rule.selector, element) then
            table.insert(matched, rule)
        end
    end

    -- 按优先级排序
    table.sort(matched, compareSpecificity)

    return matched
end
--[[
    检查选择器是否匹配元素
    @param selector string 选择器
    @param element table 元素
    @return boolean
]]
function Stylesheet._matches(selector, element)
    -- ID 选择器
    local id = extractIdFromSelector(selector)
    if id then
        if element.id ~= id then return false end
        selector = selector:gsub("#" .. id, "")
    end

    -- 类选择器
    local classes = extractClassesFromSelector(selector)
    for _, class in ipairs(classes) do
        if not element.classes or not element.classes[class] then
            return false
        end
    end

    -- 类型选择器
    local type = extractTypeFromSelector(selector)
    if type and element.type ~= type then return false end

    -- 伪类选择器
    if not checkPseudoClass(selector, element) then return false end

    return true
end
_M.Stylesheet = Stylesheet
return _M
