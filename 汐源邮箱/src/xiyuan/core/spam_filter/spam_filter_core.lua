--[[
    Spam Filter Module - Core
    垃圾邮件过滤模块 - 核心模块
    Contains core initialization, constants, and utilities.
    包含核心初始化、常量和工具函数。
]]
-- ============================================================================
-- Dependencies / 依赖
-- ============================================================================
local _platform = require("xiyuan.lib.utils.platform")
local _common = require("xiyuan.lib.utils.common")
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ or not logger then
    logger = {debug = function() end, info = function() end, warn = function() end, error = function() end}
end
-- ============================================================================
-- Constants / 常量
-- ============================================================================
local SpamLevel = {
    SAFE = "safe", LOW = "low", MEDIUM = "medium", HIGH = "high", SPAM = "spam"
}
local SpamAction = {
    DELIVER = "deliver", MARK = "mark", QUARANTINE = "quarantine", REJECT = "reject"
}
local RuleCategory = {
    KEYWORD = "keyword", HEADER = "header", SENDER = "sender",
    CONTENT = "content", LINK = "link", ATTACHMENT = "attachment"
}
local _M = {
    _VERSION = "1.0.0",
    Level = SpamLevel,
    Action = SpamAction,
    RuleCategory = RuleCategory
}
-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
local _default_config = {
    thresholds = {safe = 2, low = 4, medium = 5, high = 7, spam = 9},
    actions = {safe = SpamAction.DELIVER, low = SpamAction.DELIVER, medium = SpamAction.MARK, high = SpamAction.QUARANTINE, spam = SpamAction.REJECT},
    storage_path = "./data/spam",
    whitelist_path = "./data/spam/whitelist.txt",
    blacklist_path = "./data/spam/blacklist.txt",
    quarantine_path = "./data/spam/quarantine",
    rules_path = "./data/spam/rules.json",
    enable_whitelist = true,
    enable_blacklist = true,
    enable_quarantine = true,
    enable_auto_learn = false,
    log_scoring = true
}
local config = {}
local state = {
    rules = {}, whitelist = {}, blacklist = {}, quarantine = {},
    stats = {total_checked = 0, spam_caught = 0, false_positives = 0, false_negatives = 0, auto_learned = 0},
    initialized = false
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function get_timestamp()
    return os.date("%Y-%m-%d %H:%M:%S")
end
local function normalize_text(text)
    if not text then return "" end
    return string.lower(tostring(text)):match("^%s*(.-)%s*$")
end
local function parse_email(email_str)
    if not email_str then return nil end
    local email = email_str:match("<(.+)>") or email_str
    return normalize_text(email)
end
local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end
-- ============================================================================
-- Export / 导出
-- ============================================================================
_M.config = config
_M.state = state
_M.default_config = default_config
_M.get_timestamp = get_timestamp
_M.normalize_text = normalize_text
_M.parse_email = parse_email
_M.deep_copy = deep_copy
return _M
