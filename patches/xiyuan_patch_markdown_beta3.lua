--- 补丁: D-011 Markdown 编辑器支持
--- 文件: src/ui/xiyuan_markdown/editor.lua
--- 功能: 邮件撰写 Markdown 支持

local M = {}
M.__index = M

--- Markdown 支持模块

--- 创建 Markdown 编辑器
-- @param opts table 配置选项
function M.new_editor(opts)
    local self = setmetatable({}, M)
    self.opts = opts or {}
    self.text = ""
    self.cursor = 1
    self.history = {}
    self.history_index = 0
    self.max_history = 100
    return self
end

--- 设置内容
function M:set_text(text)
    self.text = text
    self:_push_history()
end

--- 获取 Markdown 文本
function M:get_text()
    return self.text
end

--- 转换为 HTML
-- @return string HTML 内容
function M:to_html()
    return self:_render_markdown(self.text)
end

--- Markdown 转 HTML 渲染
function M:_render_markdown(text)
    local html = text

    -- 转义 HTML 特殊字符（防止 XSS）
    html = html:gsub("&", "&amp;")
    html = html:gsub("<", "&lt;")
    html = html:gsub(">", "&gt;")

    -- 代码块
    html = html:gsub("```([^\n]*)\n(.-)```", function(lang, code)
        return '<pre><code class="language-' .. lang .. '">' .. code .. '</code></pre>'
    end)

    -- 行内代码
    html = html:gsub("`([^`]+)`", "<code>%1</code>")

    -- 标题
    html = html:gsub("^######%s*(.+)$", "<h6>%1</h6>")
    html = html:gsub("^#####%s*(.+)$", "<h5>%1</h5>")
    html = html:gsub("^####%s*(.+)$", "<h4>%1</h4>")
    html = html:gsub("^###%s*(.+)$", "<h3>%1</h3>")
    html = html:gsub("^##%s*(.+)$", "<h2>%1</h2>")
    html = html:gsub("^#%s*(.+)$", "<h1>%1</h1>")

    -- 粗体
    html = html:gsub("%*%*(.-)%*%*", "<strong>%1</strong>")
    html = html:gsub("__(.-)__", "<strong>%1</strong>")

    -- 斜体
    html = html:gsub("%*(.-)%*", "<em>%1</em>")
    html = html:gsub("_(.-)_", "<em>%1</em>")

    -- 删除线
    html = html:gsub("~~(.-)~~", "<del>%1</del>")

    -- 链接
    html = html:gsub("%[([^%]]+)%]%(([^%)]+)%)", '<a href="%2">%1</a>')

    -- 图片
    html = html:gsub("!%[([^%]]*)%]%(([^%)]+)%)", '<img src="%2" alt="%1"/>')

    -- 无序列表
    html = html:gsub("^[%-%*%]%s+(.+)$", "<li>%1</li>")

    -- 有序列表
    html = html:gsub("^%d+%.%s+(.+)$", "<li>%1</li>")

    -- 引用
    html = html:gsub("^&gt;%s*(.+)$", "<blockquote>%1</blockquote>")

    -- 水平线
    html = html:gsub("^%-%-%-%s*$", "<hr/>")

    -- 段落
    html = html:gsub("\n\n+", "</p><p>")

    -- 换行
    html = html:gsub("\n", "<br/>")

    -- 包裹在段落中
    html = "<p>" .. html .. "</p>"

    -- 清理空段落
    html = html:gsub("<p></p>", "")
    html = html:gsub("<p><br/></p>", "")

    return html
end

--- 获取纯文本（移除 Markdown 格式）
function M:to_plain_text()
    local text = self.text

    -- 移除代码块
    text = text:gsub("```.-```", "")

    -- 移除行内代码
    text = text:gsub("`[^`]+`", "")

    -- 移除标题标记
    text = text:gsub("^#+\\s*", "")

    -- 移除粗体斜体标记
    text = text:gsub("%*%*", "")
    text = text:gsub("%*", "")
    text = text:gsub("__", "")
    text = text:gsub("_", "")
    text = text:gsub("~~", "")

    -- 移除链接文字保留 URL
    text = text:gsub("%[([^%]]+)%]%(([^%)]+)%)", "%2")

    -- 移除图片
    text = text:gsub("!%[([^%]]*)%]%([^%)]+%)", "")

    -- 移除列表标记
    text = text:gsub("^[%-%*%]%s+", "")
    text = text:gsub("^%d+%.%s+", "")

    -- 移除引用标记
    text = text:gsub("^&gt;%s*", "")

    -- 移除水平线
    text = text:gsub("^%-+$", "")

    return text
end

--- 插入格式化文本
-- @param format string 格式类型 bold/italic/code/link
-- @param text string 要格式化的文本
-- @return string 格式化后的文本
function M:insert_format(format, text)
    text = text or ""

    if format == "bold" then
        return "**" .. text .. "**"
    elseif format == "italic" then
        return "*" .. text .. "*"
    elseif format == "code" then
        return "`" .. text .. "`"
    elseif format == "code_block" then
        return "```\n" .. text .. "\n```"
    elseif format == "link" then
        return "[" .. text .. "](url)"
    elseif format == "image" then
        return "![" .. text .. "](image_url)"
    elseif format == "quote" then
        return "> " .. text
    elseif format == "ul" then
        return "- " .. text
    elseif format == "ol" then
        return "1. " .. text
    elseif format == "h1" then
        return "# " .. text
    elseif format == "h2" then
        return "## " .. text
    elseif format == "h3" then
        return "### " .. text
    elseif format == "strikethrough" then
        return "~~" .. text .. "~~"
    end

    return text
end

--- 快捷键格式化
-- @param key string 快捷键
-- @param selected_text string 选中的文本
-- @return table { text, cursor_offset }
function M:format_shortcut(key, selected_text)
    local text = selected_text or ""
    local offset = 0

    if key == "Ctrl+B" then
        text = self:insert_format("bold", text)
        offset = text:len() > 0 and -2 or 0
    elseif key == "Ctrl+I" then
        text = self:insert_format("italic", text)
        offset = text:len() > 0 and -1 or 0
    elseif key == "Ctrl+K" then
        text = self:insert_format("link", text)
        offset = -1
    elseif key == "Ctrl+`" then
        text = self:insert_format("code", text)
        offset = text:len() > 0 and -1 or 0
    else
        return nil
    end

    return { text = text, cursor_offset = offset }
end

--- 预览渲染
-- @param width number 预览宽度
-- @param height number 预览高度
-- @return string 渲染后的文本
function M:render_preview(width, height)
    width = width or 80
    local html = self:to_html()

    -- 简单文本预览（用于 TUI）
    local lines = {}
    local text_lines = self.text:gmatch("[^\r\n]+")

    for line in text_lines do
        -- 移除 Markdown 标记
        line = line:gsub("#+\\s*", "")
        line = line:gsub("%*%*", "")
        line = line:gsub("%*", "")
        line = line:gsub("`", "")
        line = line:gsub("%[([^%]]+)%]%([^%)]+%)", "%1")
        line = line:gsub("!%[([^%]]*)%]%([^%)]+%)", "[图片]")

        -- 截断
        if #line > width then
            line = line:sub(1, width - 3) .. "..."
        end

        table.insert(lines, line)
    end

    return table.concat(lines, "\n")
end

--- 保存历史
function M:_push_history()
    if #self.history > 0 and self.history[#self.history] == self.text then
        return
    end

    table.insert(self.history, self.text)

    if #self.history > self.max_history then
        table.remove(self.history, 1)
    end

    self.history_index = #self.history
end

--- 撤销
function M:undo()
    if self.history_index > 1 then
        self.history_index = self.history_index - 1
        self.text = self.history[self.history_index]
        return true
    end
    return false
end

--- 重做
function M:redo()
    if self.history_index < #self.history then
        self.history_index = self.history_index + 1
        self.text = self.history[self.history_index]
        return true
    end
    return false
end

--- 导出为 MIME 格式
-- @param to string 收件人
-- @param subject string 主题
-- @return table MIME 部分
function M:export_mime(to, subject)
    local plain = self:to_plain_text()
    local html = self:to_html()

    return {
        headers = {
            To = to,
            Subject = subject,
            ["Content-Type"] = 'multipart/alternative; boundary="----=_Part_"'
        },
        parts = {
            {
                type = "text/plain",
                content = plain
            },
            {
                type = "text/html",
                content = html
            }
        }
    }
end

--- 统计信息
function M:get_stats()
    local lines = 0
    local words = 0
    local chars = #self.text
    local code_blocks = 0

    for line in self.text:gmatch("[^\r\n]+") do
        lines = lines + 1
        local line_words = 0
        for _ in line:gmatch("%S+") do
            line_words = line_words + 1
        end
        words = words + line_words
    end

    for _ in self.text:gmatch("```") do
        code_blocks = code_blocks + 1
    end
    code_blocks = math.floor(code_blocks / 2)

    return {
        lines = lines,
        words = words,
        characters = chars,
        code_blocks = code_blocks
    }
end

return M
