--[[
    Smart Labels Module - Constants, State & Label Class
    智能标签模块 - 常量、状态与标签类
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local _platform = require("xiyuan.lib.utils.platform")
local _common = require("xiyuan.lib.utils.common")
local _, _ = pcall(require, "xiyuan.core.error_codes")
local logger
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end,
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local LabelPriority = {
    LOW = 1,
    NORMAL = 2,
    HIGH = 3,
    URGENT = 4
}
local MatchType = {
    EXACT = "exact",
    CONTAINS = "contains",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    REGEX = "regex",
    DOMAIN = "domain"
}
local ConditionOperator = {
    EQUALS = "equals",
    NOT_EQUALS = "not_equals",
    CONTAINS = "contains",
    NOT_CONTAINS = "not_contains",
    STARTS_WITH = "starts_with",
    ENDS_WITH = "ends_with",
    GREATER_THAN = "greater_than",
    LESS_THAN = "less_than",
    REGEX = "regex"
}
local ConditionField = {
    FROM = "from",
    TO = "to",
    CC = "cc",
    SUBJECT = "subject",
    BODY = "body",
    ATTACHMENT = "attachment",
    DATE = "date",
    SIZE = "size",
    HAS_ATTACHMENT = "has_attachment"
}
local LabelSystemType = {
    INBOX = "inbox",
    SENT = "sent",
    DRAFT = "draft",
    TRASH = "trash",
    SPAM = "spam",
    STARRED = "starred",
    ARCHIVE = "archive",
    CUSTOM = "custom"
}
local StatsPeriod = {
    DAY = "day",
    WEEK = "week",
    MONTH = "month",
    YEAR = "year",
    ALL = "all"
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    Priority = LabelPriority,
    MatchType = MatchType,
    ConditionOperator = ConditionOperator,
    ConditionField = ConditionField,
    SystemType = LabelSystemType,
    StatsPeriod = StatsPeriod
}
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    labels = {},
    rules = {},
    assignments = {},
    stats = {
        total_labeled = 0,
        auto_labeled = 0,
        manual_labeled = 0,
        rule_matches = 0,
        recommendations_made = 0
    },
    email_index = {}
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end
local function generate_id(prefix)
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    return string.format("%s_%d_%d", prefix or "label", timestamp, random)
end
local function tokenize(text)
    if not text then return {} end
    local words = {}
    for word in string.gmatch(string.lower(text), "%w+") do
        if #word >= 2 then
            table.insert(words, word)
        end
    end
    return words
end
-- ============================================================================
-- Label Class / 标签类
-- ============================================================================
local _Label = {}
Label.__index = Label
function Label.new(data)
    local self = setmetatable({}, Label)
    self.id = data.id or generate_id("label")
    self.name = data.name or "Untitled Label"
    self.description = data.description or ""
    self.color = data.color or config.default_colors[1]
    self.icon = data.icon or ""
    self.priority = data.priority or LabelPriority.NORMAL
    self.system_type = data.system_type or LabelSystemType.CUSTOM
    self.parent_id = data.parent_id or nil
    self.children = {}
    self.email_count = 0
    self.unread_count = 0
    self.created_at = data.created_at or os.time()
    self.updated_at = data.updated_at or os.time()
    self.is_hidden = data.is_hidden or false
    self.metadata = data.metadata or {}
    return self
end
function Label:set_color(color)
    self.color = color
    self.updated_at = os.time()
end
function Label:set_icon(icon)
    self.icon = icon
    self.updated_at = os.time()
end
function Label:set_priority(priority)
    self.priority = priority
    self.updated_at = os.time()
end
function Label:add_child(child_id)
    if not self.children[child_id] then
        self.children[child_id] = true
        self.updated_at = os.time()
    end
end
function Label:remove_child(child_id)
    self.children[child_id] = nil
    self.updated_at = os.time()
end
function Label:to_table()
    return deep_copy({
        id = self.id,
        name = self.name,
        description = self.description,
        color = self.color,
        icon = self.icon,
        priority = self.priority,
        system_type = self.system_type,
        parent_id = self.parent_id,
        children = self.children,
        email_count = self.email_count,
        unread_count = self.unread_count,
        created_at = self.created_at,
        updated_at = self.updated_at,
        is_hidden = self.is_hidden,
        metadata = self.metadata
    })
end
_M.Label = Label
-- ============================================================================
-- Export shared items / 导出共享项
-- ============================================================================
return {
    _M = _M,
    state = state,
    config = config,
    logger = logger,
    LabelPriority = LabelPriority,
    MatchType = MatchType,
    ConditionOperator = ConditionOperator,
    ConditionField = ConditionField,
    LabelSystemType = LabelSystemType,
    StatsPeriod = StatsPeriod,
    deep_copy = deep_copy,
    generate_id = generate_id,
    tokenize = tokenize,
    Label = Label
}
