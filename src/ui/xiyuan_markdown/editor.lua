--[[
  xiyuan_markdown/editor.lua - Markdown 编辑器

  支持实时预览、工具栏、快捷键
]]

local xiyuan_markdown = {}
xiyuan_markdown.__index = xiyuan_markdown

-- Markdown 语法元素
local MARKDOWN_ELEMENTS = {
    HEADING = "^#+\\s",
    BOLD = "%*%*.-%*%*",
    ITALIC = "%*[^*]+%*",
    CODE = "`[^`]+`",
    CODE_BLOCK = "```.-```",
    LINK = "%[.-%]%([^)]+%)",
    IMAGE = "!%[.-%]%([^)]+%)",
    LIST = "^[%*%-]\\s",
    NUMBER_LIST = "^%d+%.\\s",
    QUOTE = "^>\\s",
    HORIZONTAL = "^---+$",
    TABLE = "^|.-|$",
}

-- 编辑模式
local EDIT_MODE = {
    EDIT = "edit",
    PREVIEW = "preview",
    SPLIT = "split",
}

-- 创建编辑器
function xiyuan_markdown.new(config)
    local self = setmetatable({}, xiyuan_markdown)
    self.content = config.content or ""
    self.mode = config.mode or EDIT_MODE.EDIT
    self.line_numbers = config.line_numbers ~= false
    self.word_wrap = config.word_wrap ~= false
    self.auto_save = config.auto_save or false
    self.auto_save_interval = config.auto_save_interval or 30
    self.syntax_theme = config.syntax_theme or "default"
    self.font_size = config.font_size or 14
    self.tab_size = config.tab_size or 4
    self.show_preview = config.show_preview ~= false
    self.on_change = config.on_change
    self.on_save = config.on_save
    self._cursor_line = 1
    self._cursor_col = 1
    self._modified = false
    return self
end

-- 获取内容
function xiyuan_markdown:get_content()
    return self.content
end

-- 设置内容
function xiyuan_markdown:set_content(content)
    self.content = content or ""
    self._modified = true
    if self.on_change then
        self.on_change(self.content)
    end
end

-- 插入文本
function xiyuan_markdown:insert(text, pos)
    pos = pos or (#self.content + 1)
    self.content = self.content:sub(1, pos - 1) .. text .. self.content:sub(pos)
    self._modified = true
end

-- 插入换行
function xiyuan_markdown:insert_line_break()
    self:insert("\n")
end

-- 包装文本
function xiyuan_markdown:wrap_selection(prefix, suffix)
    -- 简化实现
    self:insert(prefix .. suffix)
end

-- 应用格式
function xiyuan_markdown:apply_format(format)
    local formats = {
        bold = { "**", "**" },
        italic = { "*", "*" },
        code = { "`", "`" },
        code_block = { "```\n", "\n```" },
        link = { "[", "](url)" },
        image = { "![", "](url)" },
        heading1 = { "# ", "" },
        heading2 = { "## ", "" },
        heading3 = { "### ", "" },
        quote = { "> ", "" },
        bullet = { "- ", "" },
        number = { "1. ", "" },
    }

    local fmt = formats[format]
    if fmt then
        self:wrap_selection(fmt[1], fmt[2])
        return true
    end

    return false
end

-- 插入链接
function xiyuan_markdown:insert_link(text, url)
    self:insert(string.format("[%s](%s)", text or "", url or ""))
end

-- 插入图片
function xiyuan_markdown:insert_image(alt, url)
    self:insert(string.format("![%s](%s)", alt or "", url or ""))
end

-- 插入代码块
function xiyuan_markdown:insert_code_block(language)
    local lang = language or ""
    self:insert(string.format("\n```%s\n\n```\n", lang))
end

-- 插入水平线
function xiyuan_markdown:insert_horizontal_rule()
    self:insert("\n---\n")
end

-- 插入表格
function xiyuan_markdown:insert_table(rows, cols)
    rows = rows or 3
    cols = cols or 3

    local header = "|"
    for i = 1, cols do
        header = header .. " Header " .. i .. " |"
    end

    local separator = "|"
    for i = 1, cols do
        separator = separator .. " --- |"
    end

    local body = ""
    for r = 2, rows do
        body = body .. "|"
        for c = 1, cols do
            body = body .. " Cell " .. r .. "-" .. c .. " |"
        end
        body = body .. "\n"
    end

    self:insert("\n" .. header .. "\n" .. separator .. "\n" .. body)
end

-- 获取行数
function xiyuan_markdown:get_line_count()
    return select(2, self.content:gsub("\n", "\n")) + 1
end

-- 获取当前行
function xiyuan_markdown:get_current_line()
    local lines = {}
    for line in self.content:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end
    return lines[self._cursor_line] or ""
end

-- 设置光标位置
function xiyuan_markdown:set_cursor(line, col)
    self._cursor_line = line or 1
    self._cursor_col = col or 1
end

-- 获取光标位置
function xiyuan_markdown:get_cursor()
    return {
        line = self._cursor_line,
        col = self._cursor_col,
    }
end

-- 获取选中内容
function xiyuan_markdown:get_selection()
    -- 简化实现
    return ""
end

-- 撤销
function xiyuan_markdown:undo()
    -- 需要实现撤销栈
end

-- 重做
function xiyuan_markdown:redo()
    -- 需要实现重做栈
end

-- 保存
function xiyuan_markdown:save()
    self._modified = false
    if self.on_save then
        self.on_save(self.content)
    end
end

-- 标记已保存
function xiyuan_markdown:mark_clean()
    self._modified = false
end

-- 是否已修改
function xiyuan_markdown:is_modified()
    return self._modified
end

-- 统计信息
function xiyuan_markdown:get_stats()
    local lines = self:get_line_count()
    local words = select(2, self.content:gsub("%S+", ""))
    local chars = #self.content

    return {
        lines = lines,
        words = words,
        characters = chars,
        paragraphs = select(2, self.content:gsub("\n\n+", "")) + 1,
    }
end

-- 搜索和替换
function xiyuan_markdown:find(pattern, replace, options)
    options = options or {}
    local count = 0
    local content = self.content

    if options.global ~= false then
        content, count = content:gsub(pattern, replace)
        self.content = content
    else
        if self.content:match(pattern) then
            self.content = self.content:gsub(pattern, replace, 1)
            count = 1
        end
    end

    return count
end

-- 设置编辑模式
function xiyuan_markdown:set_mode(mode)
    self.mode = mode
end

-- 获取编辑模式
function xiyuan_markdown:get_mode()
    return self.mode
end

xiyuan_markdown.ELEMENT = MARKDOWN_ELEMENTS
xiyuan_markdown.MODE = EDIT_MODE

return xiyuan_markdown
