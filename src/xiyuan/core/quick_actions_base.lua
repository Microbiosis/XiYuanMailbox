--[[
    Quick Actions Module - Base Definitions
    快捷操作模块 - 基础定义
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides basic constants, configuration, utilities and initialization.
    提供基础常量、配置、工具函数和初始化功能。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local platform = require("xiyuan.lib.utils.platform")
pcall(require, "xiyuan.core.error_codes")
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
local ActionType = {
    MARK_READ = "mark_read",
    MARK_UNREAD = "mark_unread",
    MOVE = "move",
    DELETE = "delete",
    TAG = "tag",
    UNTAG = "untag",
    ARCHIVE = "archive",
    SPAM = "spam",
    NOT_SPAM = "not_spam",
    REPLY = "reply",
    FORWARD = "forward"
}
local OperationStatus = {
    SUCCESS = "success",
    PARTIAL = "partial",
    FAILED = "failed",
    UNDOABLE = "undoable"
}
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    ActionType = ActionType,
    OperationStatus = OperationStatus
}
-- Default configuration / 默认配置
local default_config = {
    max_batch_size = 100,
    undo_window = 300,
    max_undo_entries = 50,
    enable_operation_log = true,
    auto_confirm_threshold = 10,
    default_reply_template = "Thanks for your email.",
    template_storage_path = "./data/templates"
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
local state = {
    operation_history = {},
    user_templates = {},
    user_labels = {},
    initialized = false
}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
local function generate_id(prefix)
    local timestamp = os.date("%Y%m%d%H%M%S")
    local random = string.format("%04d", math.random(1, 9999))
    return (prefix or "ID") .. "_" .. timestamp .. "_" .. random
end
local function deep_copy(orig)
    if type(orig) ~= "table" then
        return orig
    end
    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = deep_copy(v)
    end
    return copy
end
local function create_operation_entry(action_type, mail_ids, details)
    return {
        id = generate_id("OP"),
        type = action_type,
        mail_ids = deep_copy(mail_ids),
        details = deep_copy(details),
        timestamp = os.time(),
        status = OperationStatus.SUCCESS
    }
end
local function validate_mail_ids(mail_ids)
    if not mail_ids or #mail_ids == 0 then
        return false, "Mail IDs list is empty"
    end
    if #mail_ids > config.max_batch_size then
        return false, "Batch size exceeds maximum (" .. config.max_batch_size .. ")"
    end
    for _, id in ipairs(mail_ids) do
        if type(id) ~= "string" or id == "" then
            return false, "Invalid mail ID"
        end
    end
    return true
end
-- ============================================================================
-- Initialization Functions / 初始化函数
-- ============================================================================
function _M.init(cfg)
    for k, v in pairs(default_config) do
        config[k] = v
    end
    if cfg then
        for k, v in pairs(cfg) do
            config[k] = v
        end
    end
    local path = config.template_storage_path
    if path and path ~= "" then
        platform.mkdir(path)
    end
    state.initialized = true
    logger.info("Quick actions initialized", {
        max_batch_size = config.max_batch_size,
        undo_window = config.undo_window
    })
    return true
end
function _M.register_user(user_id)
    if not state.initialized then
        return false
    end
    if not state.operation_history[user_id] then
        state.operation_history[user_id] = {}
    end
    if not state.user_templates[user_id] then
        state.user_templates[user_id] = {}
        _M.init_default_templates(user_id)
    end
    if not state.user_labels[user_id] then
        state.user_labels[user_id] = {}
        _M.init_default_labels(user_id)
    end
    return true
end
function _M.init_default_templates(user_id)
    state.user_templates[user_id]["ack"] = {
        id = "ack",
        name = "Acknowledgment",
        name_zh = "确认收到",
        content = "Thank you for your email. I have received it and will respond shortly.",
        content_zh = "感谢您的邮件。我已收到，将会尽快回复。",
        variables = {"sender_name"},
        created_at = os.time()
    }
    state.user_templates[user_id]["approve"] = {
        id = "approve",
        name = "Approval",
        name_zh = "批准",
        content = "Your request has been approved. Please proceed as planned.",
        content_zh = "您的请求已批准。请按计划进行。",
        variables = {},
        created_at = os.time()
    }
    state.user_templates[user_id]["reject"] = {
        id = "reject",
        name = "Rejection",
        name_zh = "拒绝",
        content = "Thank you for your request. After careful consideration, we are unable to approve it at this time.",
        content_zh = "感谢您的请求。经过慎重考虑，我们目前无法批准。",
        variables = {},
        created_at = os.time()
    }
    state.user_templates[user_id]["meeting"] = {
        id = "meeting",
        name = "Meeting Response",
        name_zh = "会议回复",
        content = "I will attend the meeting at {meeting_time}.",
        content_zh = "我将参加{meeting_time}的会议。",
        variables = {"meeting_time", "meeting_location"},
        created_at = os.time()
    }
    state.user_templates[user_id]["ooo"] = {
        id = "ooo",
        name = "Out of Office",
        name_zh = "不在办公室",
        content = "I am currently out of office and will return on {return_date}. "
            .. "For urgent matters, please contact {contact}.",
        content_zh = "我目前不在办公室，将于{return_date}返回。"
            .. "如有紧急事项，请联系{contact}。",
        variables = {"return_date", "contact"},
        created_at = os.time()
    }
end
function _M.init_default_labels(user_id)
    state.user_labels[user_id]["important"] = {
        id = "important",
        name = "Important",
        name_zh = "重要",
        color = "#FF0000",
        icon = "star",
        created_at = os.time()
    }
    state.user_labels[user_id]["work"] = {
        id = "work",
        name = "Work",
        name_zh = "工作",
        color = "#0000FF",
        icon = "briefcase",
        created_at = os.time()
    }
    state.user_labels[user_id]["personal"] = {
        id = "personal",
        name = "Personal",
        name_zh = "个人",
        color = "#00FF00",
        icon = "user",
        created_at = os.time()
    }
    state.user_labels[user_id]["followup"] = {
        id = "followup",
        name = "Follow Up",
        name_zh = "跟进",
        color = "#FFA500",
        icon = "clock",
        created_at = os.time()
    }
    state.user_labels[user_id]["pending"] = {
        id = "pending",
        name = "Pending",
        name_zh = "待处理",
        color = "#808080",
        icon = "hourglass",
        created_at = os.time()
    }
end
-- ============================================================================
-- Expose Internal Functions for Other Modules / 暴露内部函数供其他模块使用
-- ============================================================================
_M._get_state = function()
    return state
end
_M._get_config = function()
    return config
end
_M._deep_copy = deep_copy
_M._generate_id = generate_id
_M._create_operation_entry = create_operation_entry
_M._validate_mail_ids = validate_mail_ids
return _M
