--[[
XiYuanImporter - 数据导入引擎

汐源邮箱 - 潮汐之源，连接无限

支持从多种格式导入邮件数据：EML、MBOX、CSV、JSON 等。
]]

local XiYuanCache = require("xiyan.cache.XiYuanCache")

-- 简单的 JSON 解析器
--- JSON 解码 @en Decode JSON string
local function json_decode(str)
    if not str or str == "" then
        return nil
    end

    local pos = 1
    local len = #str

    --- 跳过空白 @en Skip whitespace
local function skip_ws()
        while pos <= len do
            local c = str:sub(pos, pos)
            if c ~= " " and c ~= "\t" and c ~= "\n" and c ~= "\r" then
                break
            end
            pos = pos + 1
        end
    end

    --- 解析字符串 @en Parse string value
local function parse_string()
        pos = pos + 1  -- skip opening quote
        local s = ""
        while pos <= len do
            local c = str:sub(pos, pos)
            if c == "\"" then
                pos = pos + 1
                return s
            elseif c == "\\" then
                pos = pos + 1
                local nc = str:sub(pos, pos)
                if nc == "n" then
                    s = s .. "\n"
                elseif nc == "t" then
                    s = s .. "\t"
                elseif nc == "r" then
                    s = s .. "\r"
                elseif nc == "\\" then
                    s = s .. "\\"
                elseif nc == "\"" then
                    s = s .. "\""
                else
                    s = s .. nc
                end
                pos = pos + 1
            else
                s = s .. c
                pos = pos + 1
            end
        end
        return s
    end

    --- 解析 JSON 值 @en Parse JSON value
local function parse_value()
        skip_ws()
        if pos > len then
            return nil
        end

        local c = str:sub(pos, pos)

        if c == "[" then
            pos = pos + 1
            local arr = {}
            skip_ws()
            if str:sub(pos, pos) ~= "]" then
                while true do
                    table.insert(arr, parse_value())
                    skip_ws()
                    local nc = str:sub(pos, pos)
                    if nc == "," then
                        pos = pos + 1
                    else
                        break
                    end
                end
            end
            pos = pos + 1  -- skip ]
            return arr
        elseif c == "{" then
            pos = pos + 1
            local obj = {}
            skip_ws()
            if str:sub(pos, pos) ~= "}" then
                while true do
                    skip_ws()
                    local key = parse_string()
                    skip_ws()
                    pos = pos + 1  -- skip :
                    obj[key] = parse_value()
                    skip_ws()
                    local nc = str:sub(pos, pos)
                    if nc == "," then
                        pos = pos + 1
                    else
                        break
                    end
                end
            end
            pos = pos + 1  -- skip }
            return obj
        elseif c == "\"" then
            return parse_string()
        elseif c == "t" and str:sub(pos, pos + 3) == "true" then
            pos = pos + 4
            return true
        elseif c == "f" and str:sub(pos, pos + 4) == "false" then
            pos = pos + 5
            return false
        elseif c == "n" and str:sub(pos, pos + 3) == "null" then
            pos = pos + 4
            return nil
        else
            local num_str = string.match(str:sub(pos), "^%-?[0-9]+%.?[0-9]*([eE]%+?%-?[0-9]+)?")
            if num_str then
                -- 如果只匹配到数字部分，重新匹配
                local full_num = string.match(str:sub(pos), "^%-?[0-9]+%.?[0-9]*")
                if full_num then
                    pos = pos + #full_num
                    return tonumber(full_num)
                end
            end
            return nil
        end
    end

    local ok, result = pcall(parse_value)
    if ok then
        return result
    end
    return nil
end

local XiYuanImporter = {}
XiYuanImporter.__index = XiYuanImporter
XiYuanImporter.__name = "XiYuanImporter"

-- 导入格式
XiYuanImporter.FORMAT = {
    EML = "eml",
    MBOX = "mbox",
    CSV = "csv",
    JSON = "json",
    XML = "xml",
    VCF = "vcf",
    ICS = "ics",
}

-- 导入模式
XiYuanImporter.MODE = {
    MERGE = "merge",           -- 合并（跳过已存在）
    REPLACE = "replace",       -- 替换（删除后导入）
    UPDATE = "update",         -- 更新（覆盖已存在）
}

-- 导入状态
XiYuanImporter.STATUS = {
    IDLE = "idle",
    PARSING = "parsing",
    IMPORTING = "importing",
    SUCCESS = "success",
    FAILED = "failed",
}

-- 默认配置
XiYuanImporter.DEFAULTS = {
    mode = XiYuanImporter.MODE.MERGE,
    batch_size = 50,
    validate = true,
    skip_duplicates = true,
    max_file_size = 100 * 1024 * 1024,  -- 100MB
    encoding = "utf-8",
}

--- 新建导入器实例 @en Create new importer instance
function XiYuanImporter.new(options)
    local self = setmetatable({}, XiYuanImporter)

    self._options = {}
    for k, v in pairs(XiYuanImporter.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    self._status = XiYuanImporter.STATUS.IDLE
    self._progress = 0
    self._imported_count = 0
    self._skipped_count = 0
    self._error_count = 0
    self._errors = {}

    self._cache = XiYuanCache.new({max_size = 1000, ttl = 3600})

    self._callbacks = {
        on_progress = nil,
        on_item_imported = nil,
        on_error = nil,
        on_complete = nil,
    }

    return self
end

--- 导入邮件数据 @en Import mail data from source
function XiYuanImporter:import(source, format, options)
    options = options or {}
    local opts = {}
    for k, v in pairs(self._options) do
        opts[k] = options[k] or v
    end

    self._status = XiYuanImporter.STATUS.PARSING
    self._progress = 0
    self._imported_count = 0
    self._skipped_count = 0
    self._error_count = 0
    self._errors = {}

    local parse_result = self:_parse(source, format)

    if not parse_result.success then
        self._status = XiYuanImporter.STATUS.FAILED
        return {
            success = false,
            error = parse_result.error,
        }
    end

    self._status = XiYuanImporter.STATUS.IMPORTING

    local items = parse_result.items
    local total = #items

    for i, item in ipairs(items) do
        local result = self:_import_item(item, opts)

        if result.success then
            self._imported_count = self._imported_count + 1
        elseif result.skipped then
            self._skipped_count = self._skipped_count + 1
        else
            self._error_count = self._error_count + 1
            table.insert(self._errors, result.error)
        end

        self._progress = i / total
        self:_notify_progress(self._progress, item)
    end

    self._status = XiYuanImporter.STATUS.SUCCESS

    local final_result = {
        success = true,
        imported = self._imported_count,
        skipped = self._skipped_count,
        errors = self._error_count,
        total = total,
        errors_list = self._errors,
    }

    self:_notify_complete(final_result)
    return final_result
end

--- 解析数据 @en Parse data from source
function XiYuanImporter:_parse(source, format)
    format = format or self:_detect_format(source)

    local parsers = {
        [XiYuanImporter.FORMAT.EML] = self._parse_eml,
        [XiYuanImporter.FORMAT.MBOX] = self._parse_mbox,
        [XiYuanImporter.FORMAT.CSV] = self._parse_csv,
        [XiYuanImporter.FORMAT.JSON] = self._parse_json,
        [XiYuanImporter.FORMAT.VCF] = self._parse_vcf,
        [XiYuanImporter.FORMAT.ICS] = self._parse_ics,
    }

    local parser = parsers[format]
    if not parser then
        return {success = false, error = "Unsupported format: " .. format}
    end

    return parser(self, source)
end

--- 检测格式 @en Detect data format
function XiYuanImporter:_detect_format(source)
    if type(source) == "string" then
        if source:match("^From ") then
            return XiYuanImporter.FORMAT.MBOX
        elseif source:match("^BEGIN:VCARD") then
            return XiYuanImporter.FORMAT.VCF
        elseif source:match("^BEGIN:VCALENDAR") then
            return XiYuanImporter.FORMAT.ICS
        elseif source:match("^%[") then
            return XiYuanImporter.FORMAT.JSON
        end
    end

    if source:sub(1, 4) == "From" then
        return XiYuanImporter.FORMAT.MBOX
    end

    return XiYuanImporter.FORMAT.EML
end

--- 解析 EML 格式 @en Parse EML format
function XiYuanImporter:_parse_eml(source)
    local items = {}

    if type(source) == "string" then
        local item = self:_parse_eml_content(source)
        if item then
            table.insert(items, item)
        end
    elseif type(source) == "table" then
        for _, content in ipairs(source) do
            local item = self:_parse_eml_content(content)
            if item then
                table.insert(items, item)
            end
        end
    end

    return {success = true, items = items}
end

--- 解析 EML 内容 @en Parse EML content
function XiYuanImporter:_parse_eml_content(content)
    local mail = {
        id = self:_generate_id(),
        raw = content,
        headers = {},
        attachments = {},
    }

    -- 简单解析头部
    for line in content:gmatch("([^\r\n]+)\r?\n") do
        if line == "" then
            break
        end

        local key, value = line:match("^([^:]+):%s*(.+)$")
        if key and value then
            key = key:lower()
            mail.headers[key] = value

            if key == "from" then
                mail.from = value
            elseif key == "to" then
                mail.to = value
            elseif key == "subject" then
                mail.subject = value
            elseif key == "date" then
                mail.date = self:_parse_date(value)
            elseif key == "message-id" then
                mail.message_id = value
            end
        end
    end

    -- 简单解析正文
    local body_start = content:find("\r?\n\r?\n")
    if body_start then
        mail.body = content:sub(body_start + 2)
        mail.body = mail.body:gsub("\r?\n[ \t]+", " ")  -- 折叠行
    end

    return mail
end

--- 解析 MBOX 格式 @en Parse MBOX format
function XiYuanImporter:_parse_mbox(source)
    local items = {}
    local messages = {}

    -- 按 From_ 行分割
    local current_msg = nil

    for line in source:gmatch("([^\r\n]*\r?\n?)") do
        if line:match("^From .+@.+ .+$") or line:match("^From .+@.+<") then
            if current_msg then
                table.insert(messages, current_msg)
            end
            current_msg = line
        else
            if current_msg then
                current_msg = current_msg .. line
            end
        end
    end

    if current_msg then
        table.insert(messages, current_msg)
    end

    for _, msg in ipairs(messages) do
        local item = self:_parse_eml_content(msg)
        if item then
            table.insert(items, item)
        end
    end

    return {success = true, items = items}
end

--- 解析 CSV 格式 @en Parse CSV format
function XiYuanImporter:_parse_csv(source)
    local items = {}

    local lines = {}
    for line in source:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    if #lines == 0 then
        return {success = true, items = items}
    end

    -- 简单 CSV 解析
    local headers = self:_parse_csv_line(lines[1])

    for i = 2, #lines do
        local values = self:_parse_csv_line(lines[i])
        local mail = {id = self:_generate_id(), headers = {}}

        for j, header in ipairs(headers) do
            local value = values[j] or ""
            header = header:lower():gsub(" ", "_")

            mail.headers[header] = value

            if header == "from" then
                mail.from = value
            elseif header == "to" then
                mail.to = value
            elseif header == "subject" then
                mail.subject = value
            elseif header == "date" then
                mail.date = self:_parse_date(value)
            elseif header == "body" or header == "content" then
                mail.body = value
            end
        end

        table.insert(items, mail)
    end

    return {success = true, items = items}
end

--- 解析 CSV 行 @en Parse CSV line
function XiYuanImporter:_parse_csv_line(line)
    local values = {}
    local current = ""
    local in_quotes = false

    for i = 1, #line do
        local char = line:sub(i, i)

        if char == '"' then
            in_quotes = not in_quotes
        elseif char == ',' and not in_quotes then
            table.insert(values, current)
            current = ""
        else
            current = current .. char
        end
    end

    table.insert(values, current)
    return values
end

--- 解析 JSON 格式 @en Parse JSON format
function XiYuanImporter:_parse_json(source)
    local data

    -- 支持直接传入表或字符串
    if type(source) == "table" then
        data = source
    else
        -- 使用 JSON 解析器
        data = json_decode(source)
        if not data then
            return {success = false, error = "Invalid JSON format"}
        end
    end

    local items = {}

    -- 支持数组或对象
    if type(data) == "table" and #data > 0 then
        for _, item in ipairs(data) do
            local mail = self:_normalize_json_item(item)
            table.insert(items, mail)
        end
    elseif type(data) == "table" then
        local mail = self:_normalize_json_item(data)
        table.insert(items, mail)
    end

    return {success = true, items = items}
end

--- 规范化 JSON 项 @en Normalize JSON item
function XiYuanImporter:_normalize_json_item(item)
    return {
        id = item.id or item.message_id or self:_generate_id(),
        from = item.from or item.sender or "",
        to = item.to or item.recipients or "",
        subject = item.subject or item.title or "",
        date = item.date or item.timestamp or os.time(),
        body = item.body or item.content or item.text or "",
        headers = item.headers or {},
        attachments = item.attachments or {},
        raw = item.raw or "",
    }
end

--- 解析 VCF 格式 @en Parse VCF format
function XiYuanImporter:_parse_vcf(source)
    local items = {}

    -- 分割多个 vCard
    local cards = {}
    local current = ""

    for line in source:gmatch("[^\r\n]*\r?\n?") do
        if line:match("^BEGIN:VCARD") then
            current = line
        elseif line:match("^END:VCARD") then
            current = current .. line
            table.insert(cards, current)
            current = ""
        elseif current ~= "" then
            current = current .. line
        end
    end

    for _, card in ipairs(cards) do
        local contact = self:_parse_vcard(card)
        if contact then
            table.insert(items, contact)
        end
    end

    return {success = true, items = items}
end

--- 解析 vCard @en Parse vCard
function XiYuanImporter:_parse_vcard(card)
    local contact = {
        id = self:_generate_id(),
        type = "contact",
        name = "",
        emails = {},
        phones = {},
    }

    for line in card:gmatch("[^\r\n]+") do
        if line:match("^FN:") then
            contact.name = line:match("^FN:(.+)$")
        elseif line:match("^N:") then
            contact.name = line:match("^N:(.+)$"):gsub(";", " ")
        elseif line:match("^EMAIL") then
            local email = line:match(":.+$"):sub(2)
            table.insert(contact.emails, email)
        elseif line:match("^TEL") then
            local phone = line:match(":.+$"):sub(2)
            table.insert(contact.phones, phone)
        end
    end

    return contact
end

--- 解析 ICS 格式 @en Parse ICS format
function XiYuanImporter:_parse_ics(source)
    local items = {}

    local events = {}
    local current = {}
    local in_event = false

    for line in source:gmatch("[^\r\n]*\r?\n?") do
        if line:match("^BEGIN:VEVENT") then
            in_event = true
            current = {}
        elseif line:match("^END:VEVENT") then
            in_event = false
            table.insert(events, current)
        elseif in_event then
            local key, value = line:match("^([^:]+):(.+)$")
            if key and value then
                current[key] = value
            end
        end
    end

    for _, event in ipairs(events) do
        local item = {
            id = self:_generate_id(),
            type = "event",
            summary = event.SUMMARY or "",
            description = event.DESCRIPTION or "",
            start = self:_parse_ics_date(event.DTSTART),
            end_time = self:_parse_ics_date(event.DTEND),
            location = event.LOCATION or "",
        }
        table.insert(items, item)
    end

    return {success = true, items = items}
end

--- 解析 ICS 日期 @en Parse ICS date
function XiYuanImporter:_parse_ics_date(value)
    if not value then
        return os.time()
    end

    -- ICS 日期格式: 20240115T120000Z
    local year = tonumber(value:sub(1, 4))
    local month = tonumber(value:sub(5, 6))
    local day = tonumber(value:sub(7, 8))
    local hour = tonumber(value:sub(10, 11)) or 0
    local min = tonumber(value:sub(12, 13)) or 0
    local sec = tonumber(value:sub(14, 15)) or 0

    return os.time({
        year = year,
        month = month,
        day = day,
        hour = hour,
        min = min,
        sec = sec,
    })
end

--- 导入项 @en Import item
function XiYuanImporter:_import_item(item, options)
    local result = {success = false, skipped = false}

    -- 验证
    if options.validate and not self:_validate_item(item) then
        result.error = {code = "VALIDATION_FAILED", item_id = item.id}
        return result
    end

    -- 检查重复
    if options.skip_duplicates then
        local cache_key = "imported:" .. (item.message_id or item.id)
        if self._cache:get(cache_key) then
            result.skipped = true
            return result
        end
        self._cache:set(cache_key, true)
    end

    -- 导入（这里应该是实际的数据库操作）
    -- local ok = database.insert(item)
    result.success = true

    self:_notify_item_imported(item)
    return result
end

--- 验证项 @en Validate item
function XiYuanImporter:_validate_item(item)
    -- 基本验证
    if not item.id then
        return false
    end

    -- 邮件类型需要基本字段
    if item.type ~= "contact" and item.type ~= "event" then
        if not item.from and not item.subject then
            return false
        end
    end

    return true
end

--- 解析日期 @en Parse date
function XiYuanImporter:_parse_date(value)
    if not value then
        return os.time()
    end

    -- 尝试解析 RFC 2822 日期
    local months = {
        Jan = 1, Feb = 2, Mar = 3, Apr = 4,
        May = 5, Jun = 6, Jul = 7, Aug = 8,
        Sep = 9, Oct = 10, Nov = 11, Dec = 12,
    }

    local pattern = "(%d+)%s+(%a+)%s+(%d+)%s+(%d+):(%d+):(%d+)"
    local day, month_str, year, hour, min, sec = value:match(pattern)

    if day and months[month_str] then
        return os.time({
            year = tonumber(year),
            month = months[month_str],
            day = tonumber(day),
            hour = tonumber(hour),
            min = tonumber(min),
            sec = tonumber(sec),
        })
    end

    return os.time()
end

--- 生成唯一 ID @en Generate unique ID
function XiYuanImporter:_generate_id()
    return string.format("import_%d_%d", os.time(), math.random(1000, 9999))
end

--- 通知进度 @en Notify progress
function XiYuanImporter:_notify_progress(progress, item)
    if self._callbacks.on_progress then
        self._callbacks.on_progress(progress, item)
    end
end

--- 通知导入项 @en Notify item imported
function XiYuanImporter:_notify_item_imported(item)
    if self._callbacks.on_item_imported then
        self._callbacks.on_item_imported(item)
    end
end

--- 通知完成 @en Notify complete
function XiYuanImporter:_notify_complete(result)
    if self._callbacks.on_complete then
        self._callbacks.on_complete(result)
    end
end

--- 设置进度回调 @en Set progress callback
function XiYuanImporter:on_progress(callback)
    self._callbacks.on_progress = callback
end

--- 设置导入项回调 @en Set item imported callback
function XiYuanImporter:on_item_imported(callback)
    self._callbacks.on_item_imported = callback
end

--- 设置完成回调 @en Set complete callback
function XiYuanImporter:on_complete(callback)
    self._callbacks.on_complete = callback
end

--- 设置错误回调 @en Set error callback
function XiYuanImporter:on_error(callback)
    self._callbacks.on_error = callback
end

--- 获取状态 @en Get current status
function XiYuanImporter:get_status()
    return {
        status = self._status,
        progress = self._progress,
        imported = self._imported_count,
        skipped = self._skipped_count,
        errors = self._error_count,
    }
end

--- 设置选项 @en Set option
function XiYuanImporter:set_option(key, value)
    self._options[key] = value
end

--- 获取选项 @en Get option
function XiYuanImporter:get_option(key)
    return self._options[key]
end

-- 便捷函数
--- 从文件导入（静态方法） @en Import from file (static)
function XiYuanImporter.import_file(path, format, options)
    local file = io.open(path, "r")
    if not file then
        return {success = false, error = "Cannot open file"}
    end

    local content = file:read("*a")
    file:close()

    local importer = XiYuanImporter.new(options)
    return importer:import(content, format)
end

--- 导入 JSON（静态方法） @en Import JSON (static)
function XiYuanImporter.import_json(json_string, options)
    local importer = XiYuanImporter.new(options)
    return importer:import(json_string, XiYuanImporter.FORMAT.JSON)
end

--- 导入 MBOX（静态方法） @en Import MBOX (static)
function XiYuanImporter.import_mbox(path, options)
    return XiYuanImporter.import_file(path, XiYuanImporter.FORMAT.MBOX, options)
end

--- 导入 EML（静态方法） @en Import EML (static)
function XiYuanImporter.import_eml(path, options)
    return XiYuanImporter.import_file(path, XiYuanImporter.FORMAT.EML, options)
end

return XiYuanImporter
