--[[
  xiyyuan_markdown/init.lua - Markdown 编辑器

  提供 Markdown 编辑、预览、语法高亮功能
]]

local xiyuan_markdown = {
    version = "2.0.0",
}

local Editor = require("xiyuan_markdown.editor")

xiyuan_markdown.Editor = Editor

return xiyuan_markdown
