---
--- IMAP 协议模块
--- 汐源邮箱协议服务层 - IMAP 协议入口
---

local xiyuan_imap_client = require("protocol.xiyuan_imap.client")
local xiyuan_imap_command = require("protocol.xiyuan_imap.command")
local xiyuan_imap_parser = require("protocol.xiyuan_imap.parser")
local xiyuan_imap_idle = require("protocol.xiyuan_imap.idle")

local xiyuan_imap = {
    -- 版本
    version = "2.0.0",

    -- 协议版本
    SPEC = "IMAP4rev1",

    -- 客户端类
    Client = xiyuan_imap_client,

    -- 命令
    command = xiyuan_imap_command,

    -- 解析器
    parser = xiyuan_imap_parser,

    -- IDLE 会话
    IdleSession = xiyuan_imap_idle.Session,

    -- 状态常量
    STATE = xiyuan_imap_client.STATE,

    -- 邮件标志常量
    FLAGS = {
        SEEN = "\\Seen",
        ANSWERED = "\\Answered",
        FLAGGED = "\\Flagged",
        DELETED = "\\Deleted",
        DRAFT = "\\Draft",
        RECENT = "\\Recent",
    },
}

--- 创建 IMAP 客户端
function xiyuan_imap.create_client(config)
    return xiyuan_imap_client.new(config)
end

--- 快捷登录
function xiyuan_imap.quick_connect(config)
    local client = xiyuan_imap_client.new(config)

    -- 连接
    local ok, err = client:connect()
    if not ok then
        return nil, err
    end

    -- 获取能力
    client:capability()

    -- 认证
    if config.username and config.password then
        ok, err = client:login(config.username, config.password)
        if not ok then
            client:disconnect()
            return nil, err
        end
    elseif config.token then
        ok, err = client:oauth2(config.token)
        if not ok then
            client:disconnect()
            return nil, err
        end
    end

    return client
end

--- 快捷选择邮箱
function xiyuan_imap.quick_select(config, mailbox, readonly)
    local client, err = xiyuan_imap.quick_connect(config)
    if not client then
        return nil, err
    end

    ok, err = client:select(mailbox, readonly)
    if not ok then
        client:disconnect()
        return nil, err
    end

    return client
end

-- ============================================
-- 搜索条件构建器
-- ============================================

local search_builder = {}

--- 所有条件
function search_builder.all()
    return { "ALL" }
end

--- 未读
function search_builder.unseen()
    return { "UNSEEN" }
end

--- 已读
function search_builder.seen()
    return { "SEEN" }
end

--- 重要
function search_builder.flagged()
    return { "FLAGGED" }
end

--- 有旗标
function search_builder.unflagged()
    return { "UNFLAGGED" }
end

--- 已回复
function search_builder.answered()
    return { "ANSWERED" }
end

--- 未回复
function search_builder.unanswered()
    return { "UNANSWERED" }
end

--- 草稿
function search_builder.draft()
    return { "DRAFT" }
end

--- 非草稿
function search_builder.undraft()
    return { "UNDRAFT" }
end

--- 删除
function search_builder.deleted()
    return { "DELETED" }
end

--- 未删除
function search_builder.undeleted()
    return { "UNDELETED" }
end

--- 垃圾邮件
function search_builder.spam()
    return { "KEYWORD", "$MDNSent" }
end

--- 发件人
function search_builder.from(sender)
    return { "FROM", xiyuan_string.quote_imap(sender) }
end

--- 收件人
function search_builder.to(recipient)
    return { "TO", xiyuan_string.quote_imap(recipient) }
end

--- 抄送
function search_builder.cc(recipient)
    return { "CC", xiyuan_string.quote_imap(recipient) }
end

--- 密送
function search_builder.bcc(recipient)
    return { "BCC", xiyuan_string.quote_imap(recipient) }
end

--- 主题
function search_builder.subject(text)
    return { "SUBJECT", xiyuan_string.quote_imap(text) }
end

--- 正文
function search_builder.body(text)
    return { "BODY", xiyuan_string.quote_imap(text) }
end

--- 文本
function search_builder.text(text)
    return { "TEXT", xiyuan_string.quote_imap(text) }
end

--- UID
function search_builder.uid(uid_set)
    return { "UID", tostring(uid_set) }
end

--- 序列号
function search_builder.sequence(seq_set)
    return { tostring(seq_set) }
end

--- 发送于
function search_builder.sent_before(date)
    return { "SENTBEFORE", date }
end

--- 发送于
function search_builder.sent_on(date)
    return { "SENTON", date }
end

--- 发送于之后
function search_builder.sent_since(date)
    return { "SENTSINCE", date }
end

--- 收到于之前
function search_builder.before(date)
    return { "BEFORE", date }
end

--- 收到于
function search_builder.on(date)
    return { "ON", date }
end

--- 收到于之后
function search_builder.since(date)
    return { "SINCE", date }
end

--- 尺寸大于
function search_builder.larger(size)
    return { "LARGER", tostring(size) }
end

--- 尺寸小于
function search_builder.smaller(size)
    return { "SMALLER", tostring(size) }
end

--- 文件名
function search_builder.filename(name)
    return { "FILENAME", xiyuan_string.quote_imap(name) }
end

--- 文件名不包含
function search_builder.not_filename(name)
    return { "NOT", "FILENAME", xiyuan_string.quote_imap(name) }
end

--- 或条件
function search_builder.or_cond(cond1, cond2)
    return { "OR", unpack(cond1), unpack(cond2) }
end

--- 非条件
function search_builder.not_cond(cond)
    return { "NOT", unpack(cond) }
end

--- 大小范围
function search_builder.size_range(min, max)
    if min and max then
        return search_builder["and"]({ search_builder.larger(min) }, { search_builder.smaller(max) })
    elseif min then
        return search_builder.larger(min)
    elseif max then
        return search_builder.smaller(max)
    end
    return {}
end

--- 日期范围
function search_builder.date_range(start_date, end_date)
    local result = {}
    if start_date then
        table.insert(result, { "SINCE", start_date })
    end
    if end_date then
        table.insert(result, { "BEFORE", end_date })
    end
    if #result == 2 then
        return search_builder["and"](result[1], result[2])
    elseif #result == 1 then
        return result[1]
    end
    return {}
end

--- 组合条件
function search_builder.and_all(...)
    local conditions = {...}
    local result = { "AND" }
    for _, cond in ipairs(conditions) do
        if type(cond) == "table" then
            for _, c in ipairs(cond) do
                table.insert(result, c)
            end
        end
    end
    return result
end

--- 组合多个条件
function search_builder.and_all_args(...)
    local conditions = {...}
    local result = {}
    for _, cond in ipairs(conditions) do
        if type(cond) == "table" then
            for _, c in ipairs(cond) do
                table.insert(result, c)
            end
        end
    end
    return result
end

xiyuan_imap.search = search_builder

return xiyuan_imap
