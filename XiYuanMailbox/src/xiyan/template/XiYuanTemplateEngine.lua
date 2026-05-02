--[[
XiYuanTemplateEngine.lua - XiYuan Mailbox 模板引擎主入口

汐源邮箱 - 潮汐之源，连接无限

模板渲染引擎，支持变量、条件、循环等模板语法。
]]

local XiYuanTemplate = require("xiyan.template.XiYuanTemplate")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")

-- 子模块
local XiYuanTemplateRenderer = require("xiyan.template.XiYuanTemplateRenderer")
local XiYuanTemplateHelpers = require("xiyan.template.XiYuanTemplateHelpers")
local XiYuanTemplateUtils = require("xiyan.template.XiYuanTemplateUtils")

local XiYuanTemplateEngine = {}
XiYuanTemplateEngine.__index = XiYuanTemplateEngine

-- 模板语法标记
XiYuanTemplateEngine.SYNTAX = {
    VARIABLE_START = "{{",
    VARIABLE_END = "}}",
    BLOCK_START = "{{#",
    BLOCK_END = "}}",
    BLOCK_CLOSE = "{{/",
    PARTIAL_START = "{{>",
    HELP_START = "{{?",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建模板引擎实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanTemplateEngine 引擎实例 @en Create new instance
--- function XiYuanTemplateEngine.new @en Function XiYuanTemplateEngine.new
function XiYuanTemplateEngine.new(options)
    local self = setmetatable({}, XiYuanTemplateEngine)

    options = options or {}

    -- 配置
    self._strict = options.strict or false           -- 严格模式：未定义变量报错
    self._auto_escape = options.auto_escape or true   -- 自动转义 HTML
    self._trim_whitespace = options.trim_whitespace or true  -- 去除空白

    -- 自定义分隔符
    self._left_delimiter = options.left_delimiter or "{{"
    self._right_delimiter = options.right_delimiter or "}}"

    -- 助手函数
    self._helpers = {}

    -- 渲染器
    self._renderer = XiYuanTemplateRenderer.new(self)

    -- 注册默认助手
    XiYuanTemplateHelpers.register_default_helpers(self)

    return self
end

------------------------------------------------------------------------------
-- 渲染
------------------------------------------------------------------------------

--- 渲染模板
-- @tparam string template 模板字符串
-- @tparam table data 数据 @en Render
-- @tparam table options 选项
-- @treturn string, string|nil 渲染结果和错误信息
function XiYuanTemplateEngine:render(template, data, options)
    return self._renderer:render(template, data, options)
end

--- 渲染模板对象
-- @tparam XiYuanTemplate template 模板对象
-- @tparam table data 数据
-- @tparam table options 选项
-- @treturn table, string|nil 渲染结果和错误信息
function XiYuanTemplateEngine:render_template(template_obj, data, options)
    local subject, err = self:render(template_obj:get_subject(), data, options)
    if not subject then
        return nil, err
    end

    local body, err = self:render(template_obj:get_body(), data, options)
    if not body then
        return nil, err
    end

    local html_body
    if template_obj:get_html_body() then
        html_body, err = self:render(template_obj:get_html_body(), data, options)
        if not html_body then
            return nil, err
        end
    end

    -- 增加使用计数
    template_obj:increment_usage()

    return {
        subject = subject,
        body = body,
        html_body = html_body,
    }, nil
end

------------------------------------------------------------------------------
-- 助手函数
------------------------------------------------------------------------------

--- 注册助手
-- @tparam string name 助手名称
-- @tparam function fn 助手函数
function XiYuanTemplateEngine:register_helper(name, fn)
    self._helpers[name] = fn
end

--- 获取助手列表
-- @treturn table 助手名称列表
function XiYuanTemplateEngine:list_helpers()
    local helpers = {}
    for name, _ in pairs(self._helpers or {}) do
        table.insert(helpers, name)
    end
    return helpers
end

------------------------------------------------------------------------------
-- 编译优化
------------------------------------------------------------------------------

--- 编译模板 (缓存优化) @en Compile
-- @tparam string template 模板
-- @treturn function 编译后的函数
function XiYuanTemplateEngine:compile(template)
    return function(data)
        return self:render(template, data)
    end
end

--- 解析模板（语法检查） @en Parse
-- @tparam string template 模板 @en Parse
-- @treturn table|nil, string|nil AST 或错误信息 @en Parse
function XiYuanTemplateEngine:parse(template)
    return XiYuanTemplateUtils.parse_syntax(template)
end

--- 清除缓存
function XiYuanTemplateEngine:clear_cache()
    self._compiled = {}
end

--- 获取缓存大小
-- @treturn number 缓存中的模板数量
function XiYuanTemplateEngine:get_cache_size()
    local count = 0
    for _ in pairs(self._compiled or {}) do
        count = count + 1
    end
    return count
end

--- 验证模板语法 @en Validate
-- @tparam string template 模板 @en Validate
-- @treturn boolean, string|nil 验证结果和错误信息 @en Validate
function XiYuanTemplateEngine:validate(template)
    local ast, err = self:parse(template)
    return ast ~= nil, err
end

--- 预编译助手
function XiYuanTemplateEngine:precompile_helpers()
    XiYuanTemplateHelpers.register_default_helpers(self)
end

------------------------------------------------------------------------------
-- 部分 (Partials)
------------------------------------------------------------------------------

--- 注册部分模板
-- @tparam string name 名称
-- @tparam string template 模板内容
function XiYuanTemplateEngine:register_partial(name, template)
    self._partials = self._partials or {}
    self._partials[name] = template
end

--- 加载部分模板文件
-- @tparam string path 文件路径
-- @tparam string name 名称
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
function XiYuanTemplateEngine:load_partial(path, name)
    local file, err = io.open(path, "r")
    if not file then
        return false, err
    end

    local content = file:read("*a")
    file:close()

    self:register_partial(name, content)
    return true
end

------------------------------------------------------------------------------
-- 工具方法暴露（供渲染器使用）
------------------------------------------------------------------------------

--- 获取值
-- @tparam string path 路径
-- @tparam table data 数据
-- @treturn any 值
function XiYuanTemplateEngine:_get_value(path, data)
    return XiYuanTemplateUtils.get_value(path, data)
end

--- 深度拷贝
-- @tparam table obj 对象
-- @treturn table 拷贝
function XiYuanTemplateEngine:_deep_copy(obj)
    return XiYuanTemplateUtils.deep_copy(obj)
end

--- HTML 转义
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
function XiYuanTemplateEngine:_html_escape(str)
    return XiYuanTemplateUtils.html_escape(str)
end

--- 评估条件
-- @tparam string condition 条件字符串
-- @tparam table data 数据
-- @treturn boolean 条件结果
function XiYuanTemplateEngine:_evaluate_condition(condition, data)
    return XiYuanTemplateUtils.evaluate_condition(condition, data, XiYuanStrings)
end

--- 解析助手参数
-- @tparam string args_str 参数字符串
-- @tparam table data 数据
-- @treturn table 参数列表
function XiYuanTemplateEngine:_parse_helper_args(args_str, data)
    return XiYuanTemplateUtils.parse_helper_args(args_str, data, self._helpers, self)
end

--- 预处理
-- @tparam string template 模板
-- @treturn string 处理后的模板
function XiYuanTemplateEngine:_preprocess(template)
    if self._trim_whitespace then
        template = template:gsub("[ \t]+\n", "\n")
        template = template:gsub("\n[ \t]+", "\n")
    end
    return template
end

--- 后处理
-- @tparam string result 结果
-- @tparam table options 选项
-- @treturn string 处理后的结果
function XiYuanTemplateEngine:_postprocess(result, options)
    if self._trim_whitespace then
        result = result:gsub("\n\n+", "\n\n")
        result = result:gsub("\n%s*\n$", "\n")
    end
    return result
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTemplateEngine
