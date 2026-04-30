--[[
  xiyuan_markdown - Markdown 解析和渲染

  提供 Markdown 到 HTML 的转换，支持 GFM 扩展
]]

local M = {}

-- 模块信息
M._VERSION = "1.0.0"
M._NAME = "xiyuan_markdown"
M._DESCRIPTION = "Markdown Parser and Renderer"

-- 依赖
local xiyuan_crypto = require("xiyuan_crypto")

-- Markdown 解析器
local Parser = {}
Parser.__index = Parser

function Parser.new(options)
    local self = setmetatable({}, Parser)

    options = options or {}

    -- 配置
    self.gfm = options.gfm ~= false  -- GitHub Flavored Markdown
    self.tables = options.tables ~= false
    self.breaks = options.breaks ~= false
    self.linkify = options.linkify ~= false
    self.sanitize = options.sanitize ~= false

    -- 状态
    self.tokens = {}
    self.pos = 1

    return self
end

-- 解析 Markdown 文本
function Parser:parse(text)
    self.tokens = {}
    self.pos = 1

    text = text or ""

    -- 处理行
    local lines = {}
    for line in text:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    -- 解析每个块
    local blocks = self:parse_blocks(lines)

    return blocks
end

-- 解析块
function Parser:parse_blocks(lines)
    local blocks = {}
    local i = 1

    while i <= #lines do
        local line = lines[i]

        -- 跳过空行
        if line:gmatch("%s+")() == "" then
            i = i + 1
        -- 标题
        elseif line:match("^#+%s") then
            local level, text = line:match("^(#+)%s+(.+)")
            table.insert(blocks, {type = "heading", level = #level, text = text})
            i = i + 1
        -- 分割线
        elseif line:match("^---+$") or line:match("^\\*\\*\\*+$") then
            table.insert(blocks, {type = "hr"})
            i = i + 1
        -- 引用块
        elseif line:match("^>%s") then
            local content = {}
            while i <= #lines and lines[i]:match("^>%s") do
                table.insert(content, lines[i]:sub(2):gsub("^%s+", ""))
                i = i + 1
            end
            table.insert(blocks, {type = "blockquote", content = content})
        -- 列表
        elseif line:match("^[-*+]%s") or line:match("^%d+%.%s") then
            local items = {}
            while i <= #lines and (lines[i]:match("^[-*+]%s") or lines[i]:match("^%d+%.%s")) do
                table.insert(items, lines[i]:gsub("^[-*+%d]+%.?%s", ""))
                i = i + 1
            end
            table.insert(blocks, {type = "list", items = items})
        -- 代码块
        elseif line:match("^```") then
            local lang = line:match("^```(%w*)"):gsub("%s", "")
            local content = {}
            i = i + 1
            while i <= #lines and not lines[i]:match("^```") do
                table.insert(content, lines[i])
                i = i + 1
            end
            table.insert(blocks, {type = "code", lang = lang, content = table.concat(content, "\n")})
            i = i + 1
        -- 段落
        else
            local content = {}
            while i <= #lines and lines[i] ~= "" and not lines[i]:match("^#+%s") do
                table.insert(content, lines[i])
                i = i + 1
            end
            if #content > 0 then
                table.insert(blocks, {type = "paragraph", content = table.concat(content, " ")})
            end
        end
    end

    return blocks
end

-- 渲染为 HTML
function Parser:render(blocks)
    local html = {}

    for _, block in ipairs(blocks) do
        table.insert(html, self:block_to_html(block))
    end

    return table.concat(html, "\n")
end

function Parser:block_to_html(block)
    if block.type == "heading" then
        return string.format("<h%d>%s</h%d>", block.level, self:render_inline(block.text), block.level)
    elseif block.type == "paragraph" then
        return string.format("<p>%s</p>", self:render_inline(block.content))
    elseif block.type == "hr" then
        return "<hr>"
    elseif block.type == "blockquote" then
        return string.format("<blockquote><p>%s</p></blockquote>",
            self:render_inline(table.concat(block.content, "\n")))
    elseif block.type == "code" then
        local escaped = self:escape_html(block.content)
        if block.lang ~= "" then
            return string.format('<pre><code class="language-%s">%s</code></pre>', block.lang, escaped)
        else
            return string.format("<pre><code>%s</code></pre>", escaped)
        end
    elseif block.type == "list" then
        local items = {}
        for _, item in ipairs(block.items) do
            table.insert(items, string.format("<li>%s</li>", self:render_inline(item)))
        end
        return string.format("<ul>%s</ul>", table.concat(items))
    end

    return ""
end

-- 渲染行内元素
function Parser:render_inline(text)
    text = self:escape_html(text or "")

    -- 强调和粗体
    text = text:gsub("%*%*(.-)%*%*", "<strong>%1</strong>")
    text = text:gsub("%*(.-)%*", "<em>%1</em>")
    text = text:gsub("`([^`]+)`", "<code>%1</code>")

    -- 链接
    text = text:gsub("%[(.-)%]%((.-)%)", '<a href="%2">%1</a>')

    -- 图片
    text = text:gsub("!%[(.-)%]%((.-)%)", '<img src="%2" alt="%1">')

    return text
end

-- HTML 转义
function Parser:escape_html(text)
    text = text:gsub("&", "&amp;")
    text = text:gsub("<", "&lt;")
    text = text:gsub(">", "&gt;")
    text = text:gsub('"', "&quot;")
    text = text:gsub("'", "&#39;")
    return text
end

-- 简化的 Markdown.to_html 接口
function M.parse(text, options)
    local parser = Parser.new(options)
    local blocks = parser:parse(text)
    return parser:render(blocks)
end

-- Markdown 渲染器类
M.Parser = Parser

-- 初始化
function M.init(options)
    -- 可以在这里初始化全局配置
    return M
end

return M
