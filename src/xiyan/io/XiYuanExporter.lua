--[[
XiYuanExporter - 数据导出引擎

汐源邮箱 - 潮汐之源，连接无限

支持导出邮件数据为多种格式：EML、MBOX、CSV、JSON、VCF、ICS 等。
]]

local XiYuanCache = require("xiyan.cache.XiYuanCache")

local XiYuanExporter = {}
XiYuanExporter.__index = XiYuanExporter
XiYuanExporter.__name = "XiYuanExporter"

-- 导出格式
XiYuanExporter.FORMAT = {
    EML = "eml",
    MBOX = "mbox",
    CSV = "csv",
    JSON = "json",
    XML = "xml",
    VCF = "vcf",
    ICS = "ics",
    PDF = "pdf",
    HTML = "html",
}

-- HTML 样式模板（使用 [[ ]] 避免 Lua 解析问题）
local HTML_STYLE_TEMPLATE = [[
body { font-family: Arial, sans-serif; margin: 20px; }
.email { border: 1px solid #ccc; margin: 10px 0; padding: 10px; }
.header { background: #f5f5f5; padding: 10px; }
.subject { font-weight: bold; font-size: 1.2em; }
.meta { color: #666; font-size: 0.9em; }
.body { margin-top: 10px; }
]]

-- 导出模式
XiYuanExporter.MODE = {
    SINGLE = "single",         -- 单文件
    MULTIPLE = "multiple",     -- 多文件
    ZIP = "zip",              -- ZIP 压缩
}

-- 导出状态
XiYuanExporter.STATUS = {
    IDLE = "idle",
    PREPARING = "preparing",
    EXPORTING = "exporting",
    SUCCESS = "success",
    FAILED = "failed",
}

-- 默认配置
XiYuanExporter.DEFAULTS = {
    mode = XiYuanExporter.MODE.SINGLE,
    batch_size = 50,
    include_attachments = true,
    compress = false,
    encoding = "utf-8",
    date_format = "%Y-%m-%d %H:%M:%S",
    folder_prefix = "",
    filename_template = "${subject}_${date}",
}

--- 新建导出器实例 @en Create new exporter instance
function XiYuanExporter.new(options)
    local self = setmetatable({}, XiYuanExporter)

    self._options = {}
    for k, v in pairs(XiYuanExporter.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    self._status = XiYuanExporter.STATUS.IDLE
    self._progress = 0
    self._exported_count = 0
    self._error_count = 0
    self._errors = {}

    self._callbacks = {
        on_progress = nil,
        on_item_exported = nil,
        on_error = nil,
        on_complete = nil,
    }

    return self
end

--- 导出邮件数据 @en Export mail data to specified format
function XiYuanExporter:export(mails, format, destination, options)
    options = options or {}
    local opts = {}
    for k, v in pairs(self._options) do
        opts[k] = options[k] or v
    end

    self._status = XiYuanExporter.STATUS.PREPARING
    self._progress = 0
    self._exported_count = 0
    self._error_count = 0
    self._errors = {}

    local export_format = format or XiYuanExporter.FORMAT.JSON

    self._status = XiYuanExporter.STATUS.EXPORTING

    local result

    if opts.mode == XiYuanExporter.MODE.SINGLE then
        result = self:_export_single(mails, export_format, destination, opts)
    elseif opts.mode == XiYuanExporter.MODE.MULTIPLE then
        result = self:_export_multiple(mails, export_format, destination, opts)
    else
        result = self:_export_single(mails, export_format, destination, opts)
    end

    self._status = result.success and XiYuanExporter.STATUS.SUCCESS or XiYuanExporter.STATUS.FAILED

    local final_result = {
        success = result.success,
        exported = self._exported_count,
        errors = self._error_count,
        errors_list = self._errors,
        output = result.output,
    }

    self:_notify_complete(final_result)
    return final_result
end

--- 导出单个邮件 @en Export single mail to file
function XiYuanExporter:_export_single(mails, format, destination, options)
    local formatter = self:_get_formatter(format)

    if not formatter then
        return {
            success = false,
            error = "Unsupported format: " .. format,
        }
    end

    local content = formatter(self, mails, options)

    if destination then
        local file <close> = io.open(destination, "w")
        if not file then
            return {
                success = false,
                error = "Cannot write to destination",
            }
        end
        file:write(content)
    end

    self._exported_count = #mails

    return {
        success = true,
        output = destination or content,
        content = content,
    }
end

--- 导出多个邮件 @en Export multiple mails to separate files
function XiYuanExporter:_export_multiple(mails, format, destination, options)
    local formatter = self:_get_formatter(format)

    if not formatter then
        return {
            success = false,
            error = "Unsupported format: " .. format,
        }
    end

    local ext = self:_get_extension(format)
    local exported = {}

    for i, mail in ipairs(mails) do
        local content = formatter(self, {mail}, options)

        local filename = self:_generate_filename(mail, ext, options)
        local filepath = destination and (destination .. "/" .. filename) or filename

        if destination then
            local file <close> = io.open(filepath, "w")
            if file then
                file:write(content)
                table.insert(exported, filepath)
            else
                self._error_count = self._error_count + 1
                table.insert(self._errors, {id = mail.id, error = "Cannot write file"})
            end
        else
            table.insert(exported, {filename = filename, content = content})
        end

        self._progress = i / #mails
        self:_notify_progress(self._progress, mail)
    end

    self._exported_count = #exported

    return {
        success = true,
        output = exported,
    }
end

--- 获取格式化器 @en Get formatter for specified format
function XiYuanExporter:_get_formatter(format)
    local formatters = {
        [XiYuanExporter.FORMAT.EML] = self._format_eml,
        [XiYuanExporter.FORMAT.MBOX] = self._format_mbox,
        [XiYuanExporter.FORMAT.CSV] = self._format_csv,
        [XiYuanExporter.FORMAT.JSON] = self._format_json,
        [XiYuanExporter.FORMAT.VCF] = self._format_vcf,
        [XiYuanExporter.FORMAT.ICS] = self._format_ics,
        [XiYuanExporter.FORMAT.HTML] = self._format_html,
    }

    return formatters[format]
end

--- 获取文件扩展名 @en Get file extension for format
function XiYuanExporter:_get_extension(format)
    local extensions = {
        [XiYuanExporter.FORMAT.EML] = ".eml",
        [XiYuanExporter.FORMAT.MBOX] = ".mbox",
        [XiYuanExporter.FORMAT.CSV] = ".csv",
        [XiYuanExporter.FORMAT.JSON] = ".json",
        [XiYuanExporter.FORMAT.VCF] = ".vcf",
        [XiYuanExporter.FORMAT.ICS] = ".ics",
        [XiYuanExporter.FORMAT.HTML] = ".html",
    }

    return extensions[format] or ".txt"
end

--- 生成文件名 @en Generate filename from mail data
function XiYuanExporter:_generate_filename(mail, ext, options)
    local template = options.filename_template or "${subject}_${date}"

    local subject = mail.subject or "无主题"
    subject = subject:gsub("[^%w%s%-]", ""):sub(1, 50)
    subject = subject:gsub("%s+", "_")

    local date = os.date(options.date_format or "%Y%m%d", mail.date or os.time())

    local filename = template
    filename = filename:gsub("${subject}", subject)
    filename = filename:gsub("${date}", date)
    filename = filename:gsub("${id}", mail.id or "")
    filename = filename:gsub("${from}", (mail.from or ""):gsub("[^%w]", "_"))

    return filename .. ext
end

--- 格式化 EML @en Format mail as EML
function XiYuanExporter:_format_eml(mails, options)
    local contents = {}

    for _, mail in ipairs(mails) do
        local headers = table.create(8, 0)
        local n = 0

        if mail.message_id then
            n = n + 1; headers[n] = "Message-ID: " .. mail.message_id
        end
        if mail.from then
            n = n + 1; headers[n] = "From: " .. mail.from
        end
        if mail.to then
            n = n + 1; headers[n] = "To: " .. mail.to
        end
        if mail.subject then
            n = n + 1; headers[n] = "Subject: " .. mail.subject
        end
        if mail.date then
            n = n + 1; headers[n] = "Date: " .. os.date("%a, %d %b %Y %H:%M:%S +0000", mail.date)
        end
        if mail.cc then
            n = n + 1; headers[n] = "Cc: " .. mail.cc
        end

        n = n + 1; headers[n] = "Content-Type: text/plain; charset=utf-8"
        n = n + 1; headers[n] = ""

        local content = table.concat(headers, "\r\n", 1, n) .. "\r\n" .. (mail.body or "")

        table.insert(contents, content)
    end

    return table.concat(contents, "\r\n\r\n")
end

--- 格式化 MBOX @en Format mail as MBOX
function XiYuanExporter:_format_mbox(mails, options)
    local lines = {}

    for _, mail in ipairs(mails) do
        local from_line = ""
        if mail.from and mail.date then
            from_line = string.format("From %s %s",
                mail.from, os.date("%a %b %d %H:%M:%S %Y", mail.date))
        else
            from_line = "From unknown@localhost Mon Jan 01 00:00:00 2000"
        end

        table.insert(lines, from_line)

        -- 添加头部
        if mail.id then
            table.insert(lines, "X-Mail-ID: " .. mail.id)
        end
        if mail.message_id then
            table.insert(lines, "Message-ID: " .. mail.message_id)
        elseif mail.id then
            table.insert(lines, "Message-ID: <" .. mail.id .. "@xiyuan.local>")
        end
        if mail.from then
            table.insert(lines, "From: " .. mail.from)
        end
        if mail.to then
            table.insert(lines, "To: " .. mail.to)
        end
        if mail.subject then
            table.insert(lines, "Subject: " .. mail.subject)
        end
        if mail.date then
            table.insert(lines, "Date: " .. os.date("%a, %d %b %Y %H:%M:%S +0000", mail.date))
        end
        table.insert(lines, "")

        -- 添加正文
        table.insert(lines, mail.body or "")
        table.insert(lines, "")
        table.insert(lines, "")
    end

    return table.concat(lines, "\r\n")
end

--- 格式化 CSV @en Format mail as CSV
function XiYuanExporter:_format_csv(mails, options)
    local lines = {}

    -- 表头
    table.insert(lines, "\"ID\",\"From\",\"To\",\"Subject\",\"Date\",\"Body\"")

    -- 数据行
    for _, mail in ipairs(mails) do
        local row = {
            self:_escape_csv(mail.id or ""),
            self:_escape_csv(mail.from or ""),
            self:_escape_csv(mail.to or ""),
            self:_escape_csv(mail.subject or ""),
            mail.date and os.date("%Y-%m-%d %H:%M:%S", mail.date) or "",
            self:_escape_csv(mail.body or ""),
        }

        table.insert(lines, table.concat(row, ","))
    end

    return table.concat(lines, "\r\n")
end

--- 转义 CSV 值 @en Escape CSV value
function XiYuanExporter:_escape_csv(value)
    if not value then
        return ""
    end

    value = tostring(value)
    value = value:gsub('"', '""')

    if value:match("[,\"\r\n]") then
        return '"' .. value .. '"'
    end

    return value
end

--- 格式化 JSON @en Format mail as JSON
function XiYuanExporter:_format_json(mails, options)
    local items = {}

    for _, mail in ipairs(mails) do
        local item = {
            id = mail.id,
            message_id = mail.message_id,
            from = mail.from,
            to = mail.to,
            cc = mail.cc,
            subject = mail.subject,
            date = mail.date,
            body = mail.body,
            html_body = mail.html_body,
            attachments = {},
            labels = mail.labels or mail.tags or {},
            is_read = mail.is_read,
            is_starred = mail.flagged or mail.starred,
            folder = mail.folder,
        }

        -- 格式化附件
        if options.include_attachments and mail.attachments then
            for _, att in ipairs(mail.attachments) do
                table.insert(item.attachments, {
                    filename = att.filename or att.name,
                    content_type = att.content_type or att.type,
                    size = att.size,
                })
            end
        end

        table.insert(items, item)
    end

    return self:_json_encode(items)
end

--- JSON 编码 @en Encode value as JSON
function XiYuanExporter:_json_encode(value)
    if type(value) == "nil" then
        return "null"
    elseif type(value) == "boolean" then
        return tostring(value)
    elseif type(value) == "number" then
        return tostring(value)
    elseif type(value) == "string" then
        -- JSON 标准转义
        local escaped = value
            :gsub("\\", "\\\\")
            :gsub("\"", "\\\"")
            :gsub("\n", "\\n")
            :gsub("\r", "\\r")
            :gsub("\t", "\\t")
            :gsub("\f", "\\f")
            :gsub("\b", "\\b")
        return "\"" .. escaped .. "\""
    elseif type(value) == "table" then
        local parts = {}
        local is_array = #value > 0

        if is_array then
            for _, v in ipairs(value) do
                table.insert(parts, self:_json_encode(v))
            end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            for k, v in pairs(value) do
                if type(k) == "string" then
                    table.insert(parts, string.format("%q: %s", k, self:_json_encode(v)))
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    else
        return "null"
    end
end

--- 格式化 VCF @en Format mail as VCF
function XiYuanExporter:_format_vcf(mails, options)
    local contacts = {}

    -- 只处理有邮箱地址的
    for _, mail in ipairs(mails) do
        if mail.from and mail.from ~= "" then
            local vcard = self:_create_vcard_from_sender(mail)
            table.insert(contacts, vcard)
        end
    end

    return table.concat(contacts, "\r\n")
end

--- 从发件人创建 vCard @en Create vCard from mail sender
function XiYuanExporter:_create_vcard_from_sender(mail)
    local lines = {
        "BEGIN:VCARD",
        "VERSION:3.0",
    }

    -- 从邮箱提取名称
    local name = mail.from_name or mail.from:match("^([^<]+)") or ""
    name = name:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")

    if name ~= "" then
        table.insert(lines, "FN:" .. name)
        table.insert(lines, "N:" .. name .. ";;;")
    end

    -- 提取邮箱
    local email = mail.from:match("<(.+)>") or mail.from
    if email then
        table.insert(lines, "EMAIL;TYPE=internet:" .. email)
    end

    -- 添加邮件主题作为备注
    if mail.subject then
        table.insert(lines, "NOTE:" .. self:_escape_vcard(mail.subject))
    end

    table.insert(lines, "END:VCARD")

    return table.concat(lines, "\r\n")
end

--- 转义 vCard 值 @en Escape vCard value
function XiYuanExporter:_escape_vcard(value)
    if not value then
        return ""
    end

    return value
        :gsub("\\", "\\\\")
        :gsub(",", "\\,")
        :gsub(";", "\\;")
        :gsub("\n", "\\n")
end

--- 格式化 ICS @en Format mail as ICS
function XiYuanExporter:_format_ics(mails, options)
    local events = {
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//XiYuan Mailbox//EN",
        "CALSCALE:GREGORIAN",
    }

    for _, mail in ipairs(mails) do
        -- 如果邮件包含日程相关信息，创建事件
        if mail.subject and (mail.subject:lower():match("meeting") or
           mail.subject:lower():match("calendar") or
           mail.subject:lower():match("schedule")) then
            local vevent = self:_create_vevent_from_mail(mail)
            table.insert(events, vevent)
        end
    end

    table.insert(events, "END:VCALENDAR")

    return table.concat(events, "\r\n")
end

--- 从邮件创建 VEVENT @en Create VEVENT from mail
function XiYuanExporter:_create_vevent_from_mail(mail)
    local lines = {
        "BEGIN:VEVENT",
        "UID:" .. (mail.id or self:_generate_id()) .. "@xiyuan",
    }

    if mail.subject then
        table.insert(lines, "SUMMARY:" .. self:_escape_ics(mail.subject))
    end

    if mail.date then
        table.insert(lines, "DTSTAMP:" .. os.date("%Y%m%dT%H%M%S", mail.date))
        table.insert(lines, "DTSTART:" .. os.date("%Y%m%dT%H%M%S", mail.date))
    end

    if mail.body then
        table.insert(lines, "DESCRIPTION:" .. self:_escape_ics(mail.body:sub(1, 200)))
    end

    table.insert(lines, "END:VEVENT")

    return table.concat(lines, "\r\n")
end

--- 转义 ICS 值 @en Escape ICS value
function XiYuanExporter:_escape_ics(value)
    if not value then
        return ""
    end

    return value
        :gsub("\\", "\\\\")
        :gsub(";", "\\;")
        :gsub(",", "\\,")
        :gsub("\n", "\\n")
end

--- 格式化 HTML @en Format mail as HTML
function XiYuanExporter:_format_html(mails, options)
    local parts = {
        "<!DOCTYPE html>",
        "<html>",
        "<head>",
        "<meta charset=\"utf-8\">",
        "<title>Exported Emails</title>",
        "<style>",
        HTML_STYLE_TEMPLATE,
        "</style>",
        "</head>",
        "<body>",
        "<h1>Exported Emails</h1>",
    }

    for _, mail in ipairs(mails) do
        table.insert(parts, "<div class=\"email\">")
        table.insert(parts, "<div class=\"header\">")
        table.insert(parts, "<div class=\"subject\">" .. self:_escape_html(mail.subject or "(No Subject)") .. "</div>")
        table.insert(parts, "<div class=\"meta\">")
        table.insert(parts, "<strong>From:</strong> " .. self:_escape_html(mail.from or ""))
        table.insert(parts, " <strong>To:</strong> " .. self:_escape_html(mail.to or ""))
        if mail.date then
            table.insert(parts, " <strong>Date:</strong> " .. os.date("%Y-%m-%d %H:%M", mail.date))
        end
        table.insert(parts, "</div>")
        table.insert(parts, "</div>")
        table.insert(parts, "<div class=\"body\">")
        table.insert(parts, self:_escape_html(mail.body or ""))
        table.insert(parts, "</div>")
        table.insert(parts, "</div>")
    end

    table.insert(parts, "</body>")
    table.insert(parts, "</html>")

    return table.concat(parts, "\r\n")
end

--- 转义 HTML @en Escape HTML value
function XiYuanExporter:_escape_html(value)
    if not value then
        return ""
    end
    if type(value) ~= "string" then
        value = tostring(value)
    end

    -- 链式替换 HTML 特殊字符
    value = value:gsub("&", "&amp;")
    value = value:gsub("<", "&lt;")
    value = value:gsub(">", "&gt;")
    value = value:gsub('"', "&quot;")
    value = value:gsub("'", "&#39;")
    value = value:gsub("\r\n", "<br>")
    value = value:gsub("\n", "<br>")

    return value
end

--- 生成唯一 ID @en Generate unique ID
function XiYuanExporter:_generate_id()
    return string.format("export_%d_%d", os.time(), math.random(1000, 9999))
end

--- 通知进度 @en Notify progress
function XiYuanExporter:_notify_progress(progress, mail)
    if self._callbacks.on_progress then
        self._callbacks.on_progress(progress, mail)
    end
end

--- 通知导出项 @en Notify item exported
function XiYuanExporter:_notify_item_exported(mail)
    if self._callbacks.on_item_exported then
        self._callbacks.on_item_exported(mail)
    end
end

--- 通知完成 @en Notify complete
function XiYuanExporter:_notify_complete(result)
    if self._callbacks.on_complete then
        self._callbacks.on_complete(result)
    end
end

--- 设置进度回调 @en Set progress callback
function XiYuanExporter:on_progress(callback)
    self._callbacks.on_progress = callback
end

--- 设置导出项回调 @en Set item exported callback
function XiYuanExporter:on_item_exported(callback)
    self._callbacks.on_item_exported = callback
end

--- 设置完成回调 @en Set complete callback
function XiYuanExporter:on_complete(callback)
    self._callbacks.on_complete = callback
end

--- 设置错误回调 @en Set error callback
function XiYuanExporter:on_error(callback)
    self._callbacks.on_error = callback
end

--- 获取状态 @en Get current status
function XiYuanExporter:get_status()
    return {
        status = self._status,
        progress = self._progress,
        exported = self._exported_count,
        errors = self._error_count,
    }
end

--- 设置选项 @en Set option
function XiYuanExporter:set_option(key, value)
    self._options[key] = value
end

--- 获取选项 @en Get option
function XiYuanExporter:get_option(key)
    return self._options[key]
end

-- 便捷函数
--- 导出为 JSON（静态方法） @en Export to JSON (static)
function XiYuanExporter.export_to_json(mails, options)
    local exporter = XiYuanExporter.new(options)
    return exporter:export(mails, XiYuanExporter.FORMAT.JSON, nil)
end

--- 导出为 MBOX（静态方法） @en Export to MBOX (static)
function XiYuanExporter.export_to_mbox(mails, filepath, options)
    local exporter = XiYuanExporter.new(options)
    return exporter:export(mails, XiYuanExporter.FORMAT.MBOX, filepath)
end

--- 导出为 CSV（静态方法） @en Export to CSV (static)
function XiYuanExporter.export_to_csv(mails, filepath, options)
    local exporter = XiYuanExporter.new(options)
    return exporter:export(mails, XiYuanExporter.FORMAT.CSV, filepath)
end

return XiYuanExporter
