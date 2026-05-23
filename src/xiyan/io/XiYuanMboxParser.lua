--- XiYuanMboxParser.lua - MBOX 邮箱格式解析器（薄封装层）
-- V3.5.2: 委托给 Rust ext.mbox.* 实现，消除纯 Lua MBOX 解析器。
-- @module XiYuanMboxParser

local XiYuanMboxParser = {}
XiYuanMboxParser.__index = XiYuanMboxParser

--- MBOX 格式常量
XiYuanMboxParser.FROM_LINE = "From "
XiYuanMboxParser.FROM_PATTERN = "^From%s+"
XiYuanMboxParser.HEADER_END = "\r\n\r\n"

--- 解析状态
XiYuanMboxParser.STATE = {
    READY = "ready",
    READING_HEADER = "header",
    READING_BODY = "body",
    FINISHED = "finished",
    ERROR = "error",
}

--- 错误类型
XiYuanMboxParser.ERROR = {
    INVALID_FORMAT = "invalid_format",
    MISSING_FROM = "missing_from",
    TRUNCATED = "truncated",
    IO_ERROR = "io_error",
}

--- 创建 MBOX 解析器
function XiYuanMboxParser.new(options)
    local self = setmetatable({}, XiYuanMboxParser)
    self._options = options or {}
    self._file = nil
    self._filepath = nil
    self._state = XiYuanMboxParser.STATE.READY
    self._last_error = nil
    self._stats = { parsed = 0, errors = 0 }
    self._mails = nil
    self._mail_index = 0
    return self
end

--- 打开 MBOX 文件
function XiYuanMboxParser:open(filepath)
    self._filepath = filepath
    self._state = XiYuanMboxParser.STATE.READY
    self._last_error = nil
    -- 预解析整个文件（Rust 侧一次性解析）
    local mails = ext.mbox.parse_file(filepath)
    if mails then
        self._mails = mails
        self._stats.parsed = #mails
        self._mail_index = 0
        return true
    else
        self._state = XiYuanMboxParser.STATE.ERROR
        self._last_error = "无法解析 MBOX 文件: " .. tostring(filepath)
        return false, self._last_error
    end
end

--- 关闭文件句柄
function XiYuanMboxParser:close()
    self._file = nil
    self._filepath = nil
    self._mails = nil
    self._state = XiYuanMboxParser.STATE.FINISHED
end

--- 检查是否到达文件末尾
function XiYuanMboxParser:is_eof()
    if not self._mails then return true end
    return self._mail_index >= #self._mails
end

--- 从字符串解析 MBOX 内容
function XiYuanMboxParser:parse_string(content)
    self._last_error = nil
    local mails = ext.mbox.parse(content)
    if mails then
        self._mails = mails
        self._stats.parsed = #mails
        self._mail_index = 0
        return mails
    else
        self._state = XiYuanMboxParser.STATE.ERROR
        self._last_error = "解析 MBOX 内容失败"
        self._stats.errors = self._stats.errors + 1
        return nil, self._last_error
    end
end

--- 解析下一封邮件
function XiYuanMboxParser:parse_next()
    if not self._mails then return nil end
    self._mail_index = self._mail_index + 1
    local mail = self._mails[self._mail_index]
    return mail
end

--- 解析所有邮件
function XiYuanMboxParser:parse_all()
    if not self._mails then
        return {}
    end
    return self._mails
end

--- 邮件迭代器
function XiYuanMboxParser:iter()
    local mails = self._mails or {}
    local i = 0
    local n = #mails
    return function()
        i = i + 1
        if i <= n then
            return mails[i]
        end
        return nil
    end
end

--- 获取最后的错误信息
function XiYuanMboxParser:get_last_error()
    return self._last_error
end

--- 获取解析统计信息
function XiYuanMboxParser:get_stats()
    return {
        parsed = self._stats.parsed,
        errors = self._stats.errors,
        total = self._mails and #self._mails or 0,
    }
end

--- 检测内容是否为 MBOX 格式（静态方法）
function XiYuanMboxParser.is_mbox(content)
    return ext.mbox.is_mbox(content)
end

--- 从 From 头提取邮箱地址（静态方法）
function XiYuanMboxParser.extract_address(from_header)
    return ext.mbox.extract_address(from_header)
end

--- 清理邮件正文（静态方法）
function XiYuanMboxParser.clean_body(body)
    return ext.mbox.clean_body(body)
end

return XiYuanMboxParser
