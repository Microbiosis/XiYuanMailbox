--[[
XiYuanThread - XiYuan Mailbox 邮件线程

汐源邮箱 - 潮汐之源，连接无限

提供邮件线程构建、分组、排序等功能。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local generate_id = require("xiyan.core.XiYuanStrings").generate_id
local XiYuanThread = {}
XiYuanThread.__index = XiYuanThread

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 排序方式
local SORT_BY = {
    DATE = "date",
    SUBJECT = "subject",
    FROM = "from",
    RECIPIENTS = "recipients",
    SIZE = "size",
    PRIORITY = "priority",
}

--- 排序方向
local SORT_DIR = {
    ASC = "asc",
    DESC = "desc",
}

--- 线程关系
local RELATION = {
    PARENT = "parent",
    CHILD = "child",
    SIBLING = "sibling",
    ROOT = "root",
}

--- 默认配置
local DEFAULTS = {
    sort_by = SORT_BY.DATE,
    sort_dir = SORT_DIR.DESC,
    max_depth = 10,
    collapse_enabled = true,
    max_messages_per_thread = 100,
}

------------------------------------------------------------------------------
-- 线程对象
------------------------------------------------------------------------------

---@class Thread
---@field id string 线程 ID
---@field subject string 主题
---@field root_id string 根邮件 ID
---@field messages table 邮件列表
---@field participants table 参与者列表
---@field message_count number 消息数
---@field unread_count number 未读数
---@field has_attachment boolean 是否有附件
---@field has_starred boolean 是否有点赞
---@field last_date number 最后消息时间
---@field created_at number 创建时间
---@field metadata table 元数据

---@class ThreadMessage
---@field uid number 邮件 UID
---@field thread_id string 线程 ID
---@field parent_id number 父邮件 UID
---@field subject string 主题
---@field from string 发件人
---@field to string 收件人
---@field date number 时间
---@field flags string 标志
---@field is_read boolean 是否已读
---@field is_starred boolean 是否星标
---@field depth number 深度

------------------------------------------------------------------------------
-- XiYuanThread 实现
------------------------------------------------------------------------------

--- 创建线程管理器 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanThread 线程管理器 @en Create new instance
--- 初始化线程 @en Initialize thread
function XiYuanThread.new(options)
    local self = setmetatable({}, XiYuanThread)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 线程存储
    self._threads = {}      -- thread_id -> Thread
    self._messages = {}     -- uid -> message
    self._by_subject = {}  -- subject -> thread_id[]

    -- 统计
    self._stats = {
        total_threads = 0,
        total_messages = 0,
    }

    return self
end

------------------------------------------------------------------------------
-- 线程构建
------------------------------------------------------------------------------

--- 构建线程
-- @function build
-- @tparam table messages 邮件列表
-- @tparam[opt] table options 构建选项
-- @treturn table 线程列表
--- 构建线程 @en Build thread
function XiYuanThread:build(messages, options)
    options = options or {}

    local sort_by = options.sort_by or self._options.sort_by
    local sort_dir = options.sort_dir or self._options.sort_dir

    -- 清空旧数据
    self._threads = {}
    self._messages = {}
    self._by_subject = {}

    -- 按主题分组
    for _, msg in ipairs(messages) do
        self:_add_to_subject_index(msg)
    end

    -- 构建线程
    local threads = {}

    for subject, uids in pairs(self._by_subject) do
        local thread = self:_build_thread(subject, messages, options)
        if thread then
            table.insert(threads, thread)
        end
    end

    -- 排序
    threads = self:_sort_threads(threads, sort_by, sort_dir)

    self._stats.total_threads = #threads
    self._stats.total_messages = #messages

    return threads
end

--- 添加到主题索引
-- @function _add_to_subject_index
-- @local
-- @tparam table message 邮件
--- 添加到主题索引 @en Add to subject index
function XiYuanThread:_add_to_subject_index(message)
    local subject = self:_normalize_subject(message.subject or "")
    if not subject or subject == "" then
        subject = "(无主题)"
    end

    if not self._by_subject[subject] then
        self._by_subject[subject] = {}
    end

    table.insert(self._by_subject[subject], message.uid)
end

--- 构建线程
-- @function _build_thread
-- @local
-- @tparam string subject 主题
-- @tparam table messages 邮件列表
-- @tparam table options 选项
-- @treturn table|nil 线程
--- 构建线程 @en Build thread from subject
function XiYuanThread:_build_thread(subject, messages, options)
    local subject_uids = self._by_subject[subject]
    if not subject_uids or #subject_uids == 0 then
        return nil
    end

    -- 获取相关邮件
    local thread_messages = {}
    local message_map = {}

    for _, uid in ipairs(subject_uids) do
        local msg = self:_find_message(uid, messages)
        if msg then
            table.insert(thread_messages, msg)
            message_map[uid] = msg
        end
    end

    if #thread_messages == 0 then
        return nil
    end

    -- 构建消息树
    local tree = self:_build_message_tree(thread_messages)

    -- 展平并设置深度
    local flat_messages = self:_flatten_tree(tree, 0)

    -- 计算线程信息
    local thread = {
        id = "thread_" .. self:_generate_id(),
        subject = subject,
        messages = flat_messages,
        root_id = flat_messages[1] and flat_messages[1].uid,
        message_count = #flat_messages,
        unread_count = self:_count_unread(flat_messages),
        has_attachment = self:_has_attachment(flat_messages),
        has_starred = self:_has_starred(flat_messages),
        last_date = self:_get_last_date(flat_messages),
        created_at = self:_get_first_date(flat_messages),
        participants = self:_get_participants(flat_messages),
        metadata = {},
    }

    -- 存储
    self._threads[thread.id] = thread
    for _, msg in ipairs(flat_messages) do
        msg.thread_id = thread.id
        self._messages[msg.uid] = msg
    end

    return thread
end

--- 构建消息树
-- @function _build_message_tree
-- @local
-- @tparam table messages 邮件列表
-- @treturn table 树结构
--- 构建消息树 @en Build message tree
function XiYuanThread:_build_message_tree(messages)
    -- 按时间排序
    table.sort(messages, function(a, b)
        return (a.date or 0) < (b.date or 0)
    end)

    local root = nil
    local nodes = {}

    -- 创建节点
    for _, msg in ipairs(messages) do
        nodes[msg.uid] = {
            message = msg,
            children = {},
            parent = nil,
        }
    end

    -- 建立父子关系
    for _, msg in ipairs(messages) do
        local node = nodes[msg.uid]

        -- 查找父邮件
        local parent = self:_find_parent(msg, messages)
        if parent then
            node.parent = parent.uid
            nodes[parent.uid].children[msg.uid] = node
        else
            root = node
        end
    end

    return root
end

--- 展平树
-- @function _flatten_tree
-- @local
-- @tparam table node 节点
-- @tparam number depth 深度
-- @treturn table 展平后的消息列表
--- 扁平化树 @en Flatten tree
function XiYuanThread:_flatten_tree(node, depth)
    if not node then
        return {}
    end

    local result = {}

    -- 添加当前节点
    local message = node.message
    message.depth = depth
    message.parent_id = node.parent
    message.children = {}
    for uid, child in pairs(node.children) do
        table.insert(message.children, uid)
    end

    table.insert(result, message)

    -- 按时间排序子节点
    local children = {}
    for uid, child in pairs(node.children) do
        table.insert(children, child)
    end
    table.sort(children, function(a, b)
        return (a.message.date or 0) < (b.message.date or 0)
    end)

    -- 递归添加子节点
    for _, child in ipairs(children) do
        local sub_messages = self:_flatten_tree(child, depth + 1)
        for _, sub_msg in ipairs(sub_messages) do
            table.insert(result, sub_msg)
        end
    end

    return result
end

--- 查找父邮件
-- @function _find_parent
-- @local
-- @tparam table message 当前邮件
-- @tparam table messages 所有邮件
-- @treturn table|nil 父邮件
--- 查找父消息 @en Find parent message
function XiYuanThread:_find_parent(message, messages)
    -- 检查 In-Reply-To
    local in_reply_to = message.headers and message.headers["In-Reply-To"]
    if in_reply_to then
        for _, msg in ipairs(messages) do
            if msg.message_id == in_reply_to then
                return msg
            end
        end
    end

    -- 检查 References
    local references = message.headers and message.headers["References"]
    if references then
        -- 取最后一个引用
        local last_ref = references:match("[^%s]+$")
        if last_ref then
            for _, msg in ipairs(messages) do
                if msg.message_id == last_ref then
                    return msg
                end
            end
        end
    end

    -- 基于时间查找最近的同主题邮件
    local candidates = {}
    for _, msg in ipairs(messages) do
        if msg.uid ~= message.uid and (msg.date or 0) < (message.date or 0) then
            table.insert(candidates, msg)
        end
    end

    if #candidates > 0 then
        table.sort(candidates, function(a, b)
            return (a.date or 0) > (b.date or 0)
        end)
        return candidates[1]
    end

    return nil
end

--- 标准化主题
--- 规范化主题 @en Normalize subject
function XiYuanThread:_normalize_subject(subject)
    -- 移除 Re:, Fwd: 等前缀
    subject = subject:gsub("^[Rr][Ee]:%s*", "")
    subject = subject:gsub("^[Ff][Ww][Dd]:%s*", "")
    subject = subject:gsub("^[Rr][Ee][Ff]:%s*", "")
    subject = subject:gsub("^Re[%s:]+", "")
    subject = subject:gsub("^Fwd[%s:]+", "")
    return subject
end

--- 查找邮件
--- 查找消息 @en Find message
function XiYuanThread:_find_message(uid, messages)
    for _, msg in ipairs(messages) do
        if msg.uid == uid then
            return msg
        end
    end
    return nil
end

------------------------------------------------------------------------------
-- 线程操作
------------------------------------------------------------------------------

--- 获取线程
-- @function get_thread
-- @tparam string thread_id 线程 ID
-- @treturn table|nil 线程
--- 获取线程 @en Get thread
function XiYuanThread:get_thread(thread_id)
    return self._threads[thread_id]
end

--- 获取消息所属线程
-- @function get_thread_by_message
-- @tparam number uid 邮件 UID
-- @treturn table|nil 线程
--- 按消息获取线程 @en Get thread by message
function XiYuanThread:get_thread_by_message(uid)
    local msg = self._messages[uid]
    if msg then
        return self._threads[msg.thread_id]
    end
    return nil
end

--- 获取消息
-- @function get_message
-- @tparam number uid 邮件 UID
-- @treturn table|nil 消息
--- 获取消息 @en Get message
function XiYuanThread:get_message(uid)
    return self._messages[uid]
end

--- 获取线程中的消息
-- @function get_thread_messages
-- @tparam string thread_id 线程 ID
-- @tparam[opt] boolean flat 是否展平
-- @treturn table 消息列表
--- 获取线程消息 @en Get thread messages
function XiYuanThread:get_thread_messages(thread_id, flat)
    local thread = self._threads[thread_id]
    if not thread then
        return {}
    end

    if flat then
        return thread.messages
    end

    -- 返回树结构
    return self:_build_message_tree(thread.messages)
end

--- 列出所有线程
-- @function list_threads
-- @tparam[opt] table options 选项
-- @treturn table 线程列表
--- 列出线程 @en List threads
function XiYuanThread:list_threads(options)
    options = options or {}

    local threads = {}
    for _, thread in pairs(self._threads) do
        table.insert(threads, thread)
    end

    -- 排序
    local sort_by = options.sort_by or self._options.sort_by
    local sort_dir = options.sort_dir or self._options.sort_dir
    threads = self:_sort_threads(threads, sort_by, sort_dir)

    -- 筛选
    if options.unread_only then
        threads = self:_filter_unread(threads)
    end

    if options.has_attachment then
        threads = self:_filter_has_attachment(threads)
    end

    if options.has_starred then
        threads = self:_filter_has_starred(threads)
    end

    return threads
end

--- 获取线程统计
-- @function get_stats
-- @tparam[opt] string thread_id 线程 ID
-- @treturn table 统计信息
--- 获取统计 @en Get statistics
function XiYuanThread:get_stats(thread_id)
    if thread_id then
        local thread = self._threads[thread_id]
        if thread then
            return {
                message_count = thread.message_count,
                unread_count = thread.unread_count,
                participant_count = #thread.participants,
                has_attachment = thread.has_attachment,
                has_starred = thread.has_starred,
            }
        end
        return nil
    end

    return {
        total_threads = self._stats.total_threads,
        total_messages = self._stats.total_messages,
    }
end

------------------------------------------------------------------------------
-- 线程操作
------------------------------------------------------------------------------

--- 标记线程已读 @en Mark as read
-- @function mark_read
-- @tparam string thread_id 线程 ID
function XiYuanThread:mark_read(thread_id)
    local thread = self._threads[thread_id]
    if not thread then
        return
    end

    for _, msg in ipairs(thread.messages) do
        msg.is_read = true
        msg.flags = (msg.flags or ""):gsub("\\Seen", "") .. "\\Seen"
    end

    thread.unread_count = 0
end

--- 标记线程未读 @en Mark as unread
-- @function mark_unread
-- @tparam string thread_id 线程 ID
function XiYuanThread:mark_unread(thread_id)
    local thread = self._threads[thread_id]
    if not thread then
        return
    end

    for _, msg in ipairs(thread.messages) do
        msg.is_read = false
        msg.flags = (msg.flags or ""):gsub("\\Seen", "")
    end

    thread.unread_count = thread.message_count
end

--- 标记星标
-- @function mark_starred @en Mark as starred
-- @tparam string thread_id 线程 ID
-- @tparam[opt] number uid 邮件 UID (为空则整个线程)
function XiYuanThread:mark_starred(thread_id, uid)
    local thread = self._threads[thread_id]
    if not thread then
        return
    end

    if uid then
        local msg = self._messages[uid]
        if msg then
            msg.is_starred = true
            msg.flags = (msg.flags or "") .. "\\Flagged"
        end
    else
        for _, msg in ipairs(thread.messages) do
            msg.is_starred = true
            msg.flags = (msg.flags or "") .. "\\Flagged"
        end
    end

    thread.has_starred = true
end

--- 取消星标
-- @function mark_unstarred
-- @tparam string thread_id 线程 ID
-- @tparam[opt] number uid 邮件 UID
function XiYuanThread:mark_unstarred(thread_id, uid)
    local thread = self._threads[thread_id]
    if not thread then
        return
    end

    if uid then
        local msg = self._messages[uid]
        if msg then
            msg.is_starred = false
            msg.flags = (msg.flags or ""):gsub("\\Flagged", "")
        end
    else
        for _, msg in ipairs(thread.messages) do
            msg.is_starred = false
            msg.flags = (msg.flags or ""):gsub("\\Flagged", "")
        end
    end

    thread.has_starred = self:_has_starred(thread.messages)
end

--- 归档线程 @en Archive mail
-- @function archive
-- @tparam string thread_id 线程 ID
function XiYuanThread:archive(thread_id)
    -- 触发归档事件
    local thread = self._threads[thread_id]
    if thread then
        self:_emit("thread_archived", thread)
    end
end

--- 删除线程 @en Delete mail
-- @function delete @en Delete
-- @tparam string thread_id 线程 ID @en Delete
function XiYuanThread:delete(thread_id)
    local thread = self._threads[thread_id]
    if thread then
        for _, msg in ipairs(thread.messages) do
            self._messages[msg.uid] = nil
        end
        self._threads[thread_id] = nil
        self._stats.total_threads = self._stats.total_threads - 1
        self._stats.total_messages = self._stats.total_messages - thread.message_count
    end
end

------------------------------------------------------------------------------
-- 排序和筛选
------------------------------------------------------------------------------

--- 排序线程
function XiYuanThread:_sort_threads(threads, sort_by, sort_dir)
    local compare

    if sort_by == SORT_BY.DATE then
        compare = function(a, b)
            return a.last_date < b.last_date
        end
    elseif sort_by == SORT_BY.SUBJECT then
        compare = function(a, b)
            return a.subject < b.subject
        end
    elseif sort_by == SORT_BY.FROM then
        compare = function(a, b)
            local from_a = a.messages[1] and a.messages[1].from or ""
            local from_b = b.messages[1] and b.messages[1].from or ""
            return from_a < from_b
        end
    elseif sort_by == SORT_BY.SIZE then
        compare = function(a, b)
            local size_a = 0
            local size_b = 0
            for _, msg in ipairs(a.messages) do
                size_a = size_a + (msg.size or 0)
            end
            for _, msg in ipairs(b.messages) do
                size_b = size_b + (msg.size or 0)
            end
            return size_a < size_b
        end
    end

    if compare then
        table.sort(threads, compare)
        if sort_dir == SORT_DIR.DESC then
            local reversed = {}
            for i = #threads, 1, -1 do
                table.insert(reversed, threads[i])
            end
            threads = reversed
        end
    end

    return threads
end

--- 筛选未读
function XiYuanThread:_filter_unread(threads)
    local result = {}
    for _, thread in ipairs(threads) do
        if thread.unread_count > 0 then
            table.insert(result, thread)
        end
    end
    return result
end

--- 筛选有附件
function XiYuanThread:_filter_has_attachment(threads)
    local result = {}
    for _, thread in ipairs(threads) do
        if thread.has_attachment then
            table.insert(result, thread)
        end
    end
    return result
end

--- 筛选星标
function XiYuanThread:_filter_has_starred(threads)
    local result = {}
    for _, thread in ipairs(threads) do
        if thread.has_starred then
            table.insert(result, thread)
        end
    end
    return result
end

------------------------------------------------------------------------------
-- 统计辅助
------------------------------------------------------------------------------

function XiYuanThread:_count_unread(messages)
    local count = 0
    for _, msg in ipairs(messages) do
        if not msg.is_read then
            count = count + 1
        end
    end
    return count
end

function XiYuanThread:_has_attachment(messages)
    for _, msg in ipairs(messages) do
        if msg.attachments and #msg.attachments > 0 then
            return true
        end
    end
    return false
end

function XiYuanThread:_has_starred(messages)
    for _, msg in ipairs(messages) do
        if msg.is_starred then
            return true
        end
    end
    return false
end

function XiYuanThread:_get_last_date(messages)
    local last = 0
    for _, msg in ipairs(messages) do
        if msg.date and msg.date > last then
            last = msg.date
        end
    end
    return last
end

function XiYuanThread:_get_first_date(messages)
    local first = math.huge
    for _, msg in ipairs(messages) do
        if msg.date and msg.date < first then
            first = msg.date
        end
    end
    return first == math.huge and 0 or first
end

function XiYuanThread:_get_participants(messages)
    local participants = {}
    local seen = {}

    for _, msg in ipairs(messages) do
        if msg.from and not seen[msg.from] then
            seen[msg.from] = true
            table.insert(participants, msg.from)
        end
        if msg.to and not seen[msg.to] then
            seen[msg.to] = true
            table.insert(participants, msg.to)
        end
    end

    return participants
end

------------------------------------------------------------------------------
-- 事件
------------------------------------------------------------------------------

function XiYuanThread:_emit(event, ...)
    local handlers = self._event_handlers and self._event_handlers[event]
    if not handlers then return end
    local args = {...}
    for _, handler in ipairs(handlers) do
        pcall(handler, table.unpack(args))
    end
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

function XiYuanThread:_generate_id()
    return generate_id("thread_")
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanThread.SORT_BY = SORT_BY
XiYuanThread.SORT_DIR = SORT_DIR
XiYuanThread.RELATION = RELATION

return XiYuanThread
