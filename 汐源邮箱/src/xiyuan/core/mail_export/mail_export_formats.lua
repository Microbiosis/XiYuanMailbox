--[[
    Mail Export Formats - Format Converters
    邮件导出格式 - 格式转换器
    Provides format conversion for email export (EML, JSON, HTML, TXT, CSV).
    提供邮件导出格式转换（EML、JSON、HTML、TXT、CSV）。
]]
-- ============================================================================
-- Load dependencies / 加载依赖
-- ============================================================================
local utils = require("xiyuan.core.mail_export.mail_export_utils")

-- Unused imports intentionally kept for API consistency
-- local constants = require("xiyuan.core.mail_export.mail_export_constants")

local escape_json = utils.escape_json
local escape_csv = utils.escape_csv
local format_date = utils.format_date
local generate_file_id = utils.generate_file_id

-- ============================================================================
-- JSON Encoding Functions / JSON编码函数
-- ============================================================================
local function json_encode_value(value)
    if value == nil then return "" end
    return escape_json(tostring(value))
end

local function json_encode_object(obj, indent_level, indent_str)
    indent_level = indent_level or 0
    indent_str = indent_str or "    "
    local parts = {"{"}
    local keys = {}
    for k, _ in pairs(obj) do
        table.insert(keys, k)
    end
    table.sort(keys)
    for i, k in ipairs(keys) do
        local v = obj[k]
        if i > 1 then
            table.insert(parts, ",")
        end
        if indent_level > 0 then
            table.insert(parts, "\n" .. string.rep(indent_str, indent_level + 1))
        end
        table.insert(parts, "\"" .. escape_json(k) .. "\":")
        if type(v) == "table" then
            if #v > 0 and type(v[1]) ~= "table" then
                table.insert(parts, "[")
                for j, item in ipairs(v) do
                    if j > 1 then table.insert(parts, ",") end
                    table.insert(parts, "\"" .. json_encode_value(item) .. "\"")
                end
                table.insert(parts, "]")
            else
                table.insert(parts, json_encode_object(v, indent_level + 1, indent_str))
            end
        else
            table.insert(parts, "\"" .. json_encode_value(v) .. "\"")
        end
    end
    if indent_level > 0 then
        table.insert(parts, "\n" .. string.rep(indent_str, indent_level))
    end
    table.insert(parts, "}")
    return table.concat(parts, "")
end

local function json_encode_array(arr, indent_level, indent_str)
    indent_level = indent_level or 0
    indent_str = indent_str or "    "
    local parts = {"["}
    for i, item in ipairs(arr) do
        if i > 1 then table.insert(parts, ",") end
        if indent_level >= 0 then
            table.insert(parts, "\n" .. string.rep(indent_str, indent_level + 1))
        end
        if type(item) == "table" then
            table.insert(parts, json_encode_object(item, indent_level + 1, indent_str))
        else
            table.insert(parts, "\"" .. json_encode_value(item) .. "\"")
        end
    end
    if indent_level >= 0 and #arr > 0 then
        table.insert(parts, "\n" .. string.rep(indent_str, indent_level))
    end
    table.insert(parts, "]")
    return table.concat(parts, "")
end

local function build_mail_json_parts(mail)
    local json_parts = {"{"}
    local first = true
    local string_fields = {"message_id", "from", "to", "cc", "bcc", "subject", "date", "timestamp"}
    for _, field in ipairs(string_fields) do
        if mail[field] then
            if not first then table.insert(json_parts, ",") end
            table.insert(json_parts, "\"" .. field .. "\":\"" .. json_encode_value(mail[field]) .. "\"")
            first = false
        end
    end
    if mail.body then
        if not first then table.insert(json_parts, ",") end
        table.insert(json_parts, "\"body\":\"" .. json_encode_value(mail.body) .. "\"")
        first = false
    end
    if mail.body_html then
        if not first then table.insert(json_parts, ",") end
        table.insert(json_parts, "\"body_html\":\"" .. json_encode_value(mail.body_html) .. "\"")
        first = false
    end
    if mail.headers then
        if not first then table.insert(json_parts, ",") end
        table.insert(json_parts, "\"headers\":")
        table.insert(json_parts, json_encode_object(mail.headers))
        first = false
    end
    if mail.attachments and #mail.attachments > 0 then
        if not first then table.insert(json_parts, ",") end
        table.insert(json_parts, "\"attachments\":")
        table.insert(json_parts, json_encode_array(mail.attachments))
        first = false
    end
    if mail.tags and #mail.tags > 0 then
        if not first then table.insert(json_parts, ",") end
        table.insert(json_parts, "\"tags\":")
        table.insert(json_parts, json_encode_array(mail.tags))
    end
    table.insert(json_parts, "}")
    return json_parts
end

-- ============================================================================
-- Format Converters / 格式转换器
-- ============================================================================
local function to_eml(mail)
    local lines = {}
    if mail.headers and mail.headers.from then
        table.insert(lines, "From: " .. mail.headers.from)
    elseif mail.from then
        table.insert(lines, "From: " .. mail.from)
    end
    if mail.headers and mail.headers.to then
        table.insert(lines, "To: " .. mail.headers.to)
    elseif mail.to then
        table.insert(lines, "To: " .. mail.to)
    end
    if mail.cc and mail.cc ~= "" then
        if mail.headers and mail.headers.cc then
            table.insert(lines, "Cc: " .. mail.headers.cc)
        else
            table.insert(lines, "Cc: " .. mail.cc)
        end
    end
    local subject = mail.subject or ""
    if mail.headers and mail.headers.subject then
        subject = mail.headers.subject
    end
    table.insert(lines, "Subject: " .. subject)
    local date = mail.date or mail.timestamp or os.time()
    table.insert(lines, "Date: " .. format_date(date, "%a, %d %b %Y %H:%M:%S +0000"))
    local msg_id = mail.message_id or ("<" .. generate_file_id() .. "@local>")
    table.insert(lines, "Message-ID: " .. msg_id)
    table.insert(lines, "MIME-Version: 1.0")
    if mail.body_html and mail.body_html ~= "" then
        table.insert(lines, "Content-Type: text/html; charset=UTF-8")
    else
        table.insert(lines, "Content-Type: text/plain; charset=UTF-8")
    end
    table.insert(lines, "Content-Transfer-Encoding: 8bit")
    table.insert(lines, "")
    if mail.body_html and mail.body_html ~= "" then
        table.insert(lines, mail.body_html)
    elseif mail.body then
        table.insert(lines, mail.body)
    end
    return table.concat(lines, "\r\n")
end

local function to_json(mail)
    local json_parts = build_mail_json_parts(mail)
    return table.concat(json_parts, "")
end

local function to_html(mail)
    local lines = {}
    table.insert(lines, "<!DOCTYPE html>")
    table.insert(lines, "<html>")
    table.insert(lines, "<head>")
    table.insert(lines, "<meta charset=\"UTF-8\">")
    table.insert(lines, "<title>" .. escape_json(mail.subject or "Email") .. "</title>")
    table.insert(lines, "<style>")
    table.insert(lines, "body { font-family: Arial, sans-serif; margin: 20px; }")
    table.insert(lines, ".header { background: #f5f5f5; padding: 15px; border-radius: 5px; }")
    table.insert(lines, ".field { margin: 5px 0; }")
    table.insert(lines, ".label { font-weight: bold; color: #333; }")
    table.insert(lines, ".body { margin-top: 20px; white-space: pre-wrap; }")
    table.insert(lines, ".attachments { margin-top: 20px; }")
    table.insert(lines, "</style>")
    table.insert(lines, "</head>")
    table.insert(lines, "<body>")
    table.insert(lines, '<div class="header">')
    if mail.from then
        local from_line = '<div class="field"><span class="label">From:</span> '
            .. escape_json(mail.from) .. '</div>'
        table.insert(lines, from_line)
    end
    if mail.to then
        local to_line = '<div class="field"><span class="label">To:</span> '
            .. escape_json(mail.to) .. '</div>'
        table.insert(lines, to_line)
    end
    if mail.cc then
        local cc_line = '<div class="field"><span class="label">Cc:</span> '
            .. escape_json(mail.cc) .. '</div>'
        table.insert(lines, cc_line)
    end
    if mail.subject then
        local subj_line = '<div class="field"><span class="label">Subject:</span> '
            .. escape_json(mail.subject) .. '</div>'
        table.insert(lines, subj_line)
    end
    if mail.date then
        local date_line = '<div class="field"><span class="label">Date:</span> '
            .. escape_json(mail.date) .. '</div>'
        table.insert(lines, date_line)
    end
    table.insert(lines, "</div>")
    table.insert(lines, "<div class=\"body\">")
    if mail.body_html and mail.body_html ~= "" then
        table.insert(lines, mail.body_html)
    elseif mail.body then
        table.insert(lines, escape_json(mail.body):gsub("\\n", "<br>"))
    else
        table.insert(lines, "(No content)")
    end
    table.insert(lines, "</div>")
    if mail.attachments and #mail.attachments > 0 then
        table.insert(lines, "<div class=\"attachments\">")
        table.insert(lines, "<h3>Attachments:</h3>")
        table.insert(lines, "<ul>")
        for _, att in ipairs(mail.attachments) do
            local att_size = att.size or 0
            local att_name = escape_json(att.filename or "unknown")
            local att_line = "<li>" .. att_name .. " (" .. att_size .. " bytes)</li>"
            table.insert(lines, att_line)
        end
        table.insert(lines, "</ul>")
        table.insert(lines, "</div>")
    end
    table.insert(lines, "</body>")
    table.insert(lines, "</html>")
    return table.concat(lines, "\n")
end

local function to_txt(mail)
    local lines = {}
    table.insert(lines, "=" .. string.rep("=", 70))
    table.insert(lines, "From: " .. (mail.from or ""))
    table.insert(lines, "To: " .. (mail.to or ""))
    if mail.cc and mail.cc ~= "" then
        table.insert(lines, "Cc: " .. mail.cc)
    end
    table.insert(lines, "Subject: " .. (mail.subject or ""))
    table.insert(lines, "Date: " .. (mail.date or ""))
    table.insert(lines, "=" .. string.rep("=", 70))
    table.insert(lines, "")
    if mail.body then
        table.insert(lines, mail.body)
    elseif mail.body_html then
        local text = mail.body_html:gsub("<[^>]+>", "")
        text = text:gsub("&nbsp;", " ")
        text = text:gsub("&lt;", "<")
        text = text:gsub("&gt;", ">")
        text = text:gsub("&amp;", "&")
        table.insert(lines, text)
    else
        table.insert(lines, "(No content)")
    end
    if mail.attachments and #mail.attachments > 0 then
        table.insert(lines, "")
        table.insert(lines, "=" .. string.rep("=", 70))
        table.insert(lines, "Attachments:")
        for _, att in ipairs(mail.attachments) do
            table.insert(lines, "- " .. (att.filename or "unknown") .. " (" .. (att.size or 0) .. " bytes)")
        end
    end
    return table.concat(lines, "\n")
end

local function to_csv_row(mail)
    local fields = {
        mail.message_id or "",
        mail.from or "",
        mail.to or "",
        mail.cc or "",
        mail.subject or "",
        mail.date or "",
        mail.body or "",
        mail.body_html and "yes" or "no",
        mail.attachments and tostring(#mail.attachments) or "0"
    }
    local escaped = {}
    for _, field in ipairs(fields) do
        table.insert(escaped, escape_csv(field))
    end
    return table.concat(escaped, ",")
end

-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    to_eml = to_eml,
    to_json = to_json,
    to_html = to_html,
    to_txt = to_txt,
    to_csv_row = to_csv_row
}

return _M
