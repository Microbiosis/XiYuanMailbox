--[[
    XiYuanTemplateEngine.lua - 模板引擎（薄封装层）
    -- @module XiYuanTemplateEngine

    V3.5.2: 引擎逻辑迁移到 Flutter (TemplateEngine Dart class)。
    保留 OOP API 供 Lua 侧兼容调用。
]]

local XiYuanTemplate = require("xiyan.template.XiYuanTemplate")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")
local XiYuanTemplateRenderer = require("xiyan.template.XiYuanTemplateRenderer")
local XiYuanTemplateHelpers = require("xiyan.template.XiYuanTemplateHelpers")
local XiYuanTemplateUtils = require("xiyan.template.XiYuanTemplateUtils")

local XiYuanTemplateEngine = {}
XiYuanTemplateEngine.__index = XiYuanTemplateEngine

XiYuanTemplateEngine.SYNTAX = {
    VARIABLE_START = "{{",  VARIABLE_END = "}}",
    BLOCK_START = "{{#",    BLOCK_END = "}}",
    BLOCK_CLOSE = "{{/",    PARTIAL_START = "{{>",
    HELP_START = "{{?",
}

function XiYuanTemplateEngine.new(options)
    local self = setmetatable({}, XiYuanTemplateEngine)
    options = options or {}
    self._strict = options.strict or false
    self._auto_escape = options.auto_escape ~= false
    self._trim_whitespace = options.trim_whitespace ~= false
    self._left_delimiter = options.left_delimiter or "{{"
    self._right_delimiter = options.right_delimiter or "}}"
    self._helpers = {}
    self._renderer = XiYuanTemplateRenderer.new(self)
    XiYuanTemplateHelpers.register_default_helpers(self)
    return self
end

function XiYuanTemplateEngine:render(template, data, options)
    return self._renderer:render(template, data, options)
end

function XiYuanTemplateEngine:render_template(template_obj, data, options)
    local subject, err = self:render(template_obj:get_subject(), data, options)
    if not subject then return nil, err end
    local body, err2 = self:render(template_obj:get_body(), data, options)
    if not body then return nil, err2 end
    local html_body
    if template_obj:get_html_body() then
        html_body, err = self:render(template_obj:get_html_body(), data, options)
        if not html_body then return nil, err end
    end
    template_obj:increment_usage()
    return { subject = subject, body = body, html_body = html_body }, nil
end

function XiYuanTemplateEngine:register_helper(name, fn)  self._helpers[name] = fn end
function XiYuanTemplateEngine:list_helpers()
    local h = {}; for name in pairs(self._helpers or {}) do h[#h+1] = name end; return h
end
function XiYuanTemplateEngine:compile(template)
    return function(data) return self:render(template, data) end
end
function XiYuanTemplateEngine:parse(template) return XiYuanTemplateUtils.parse_syntax(template) end
function XiYuanTemplateEngine:validate(template)
    local ast, err = self:parse(template); return ast ~= nil, err
end
function XiYuanTemplateEngine:register_partial(name, template)
    self._partials = self._partials or {}; self._partials[name] = template
end
function XiYuanTemplateEngine:load_partial(path, name)
    local f, err = io.open(path, "r"); if not f then return false, err end
    self:register_partial(name, f:read("*a")); f:close(); return true
end

-- 内部工具 (供渲染器调用)
function XiYuanTemplateEngine:_get_value(path, data) return XiYuanTemplateUtils.get_value(path, data) end
function XiYuanTemplateEngine:_deep_copy(obj) return XiYuanTemplateUtils.deep_copy(obj) end
function XiYuanTemplateEngine:_html_escape(str) return XiYuanTemplateUtils.html_escape(str) end
function XiYuanTemplateEngine:_evaluate_condition(cond, data) return XiYuanTemplateUtils.evaluate_condition(cond, data, XiYuanStrings) end
function XiYuanTemplateEngine:_parse_helper_args(args, data) return XiYuanTemplateUtils.parse_helper_args(args, data, self._helpers, self) end
function XiYuanTemplateEngine:_preprocess(t) if self._trim_whitespace then t = t:gsub("[ \t]*\n[ *	]*", "\n") end; return t end
function XiYuanTemplateEngine:_postprocess(r, _opts) if self._trim_whitespace then r = r:gsub("\n\n+", "\n\n") end; return r end

return XiYuanTemplateEngine
