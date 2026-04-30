--[[
  xiyuan_signature/editor.lua - 签名编辑器

  提供签名编辑界面和模板支持
]]

local SignatureEditor = {}
SignatureEditor.__index = SignatureEditor

-- 编辑模式
local EDIT_MODE = {
    TEXT = "text",
    HTML = "html",
    RICH = "rich",
    MARKDOWN = "markdown",
}

-- 创建编辑器
function SignatureEditor.new(config)
    local self = setmetatable({}, SignatureEditor)
    self.signature = config.signature
    self.mode = config.mode or EDIT_MODE.TEXT
    self.on_save = config.on_save
    self.on_cancel = config.on_cancel
    self.on_preview = config.on_preview
    self.variables = config.variables or {}
    self.templates = config.templates or {}
    return self
end

-- 获取内容
function SignatureEditor:get_content()
    if self.signature then
        return self.signature.content
    end
    return ""
end

-- 设置内容
function SignatureEditor:set_content(content)
    if self.signature then
        self.signature:update(content)
    end
end

-- 解析变量
function SignatureEditor:parse_variables(content)
    local result = content

    for var, value in pairs(self.variables) do
        result = result:gsub("%{" .. var .. "%}", value or "")
    end

    return result
end

-- 插入变量
function SignatureEditor:insert_variable(var_name)
    return "{" .. var_name .. "}"
end

-- 获取可用变量列表
function SignatureEditor:get_available_variables()
    return {
        { name = "name", label = "姓名", example = "张三" },
        { name = "title", label = "职位", example = "软件工程师" },
        { name = "company", label = "公司", example = "汐源科技" },
        { name = "email", label = "邮箱", example = "zhangsan@example.com" },
        { name = "phone", label = "电话", example = "138-0000-0000" },
        { name = "mobile", label = "手机", example = "139-0000-0000" },
        { name = "website", label = "网站", example = "www.example.com" },
        { name = "address", label = "地址", example = "北京市朝阳区..." },
        { name = "date", label = "日期", example = os.date("%Y-%m-%d") },
        { name = "time", label = "时间", example = os.date("%H:%M:%S") },
    }
end

-- 添加模板
function SignatureEditor:add_template(name, content)
    table.insert(self.templates, {
        name = name,
        content = content,
    })
end

-- 获取预设模板
function SignatureEditor:get_preset_templates()
    return {
        {
            name = "简洁",
            content = [[
{name}
{title} | {company}
邮箱: {email} | 电话: {phone}
            ]],
        },
        {
            name = "专业",
            content = [[
{name}
{title}

{company}
{address}

邮箱: {email}
电话: {phone}
网站: {website}
            ]],
        },
        {
            name = "社交",
            content = [[
{name}
{title} @ {company}

📧 {email}
📱 {mobile}
🌐 {website}
            ]],
        },
    }
end

-- 预览
function SignatureEditor:preview()
    local content = self:get_content()
    content = self:parse_variables(content)

    if self.on_preview then
        return self.on_preview(content)
    end

    return content
end

-- 保存
function SignatureEditor:save()
    if self.signature then
        local valid, err = self.signature:validate()
        if not valid then
            return false, err
        end
    end

    if self.on_save then
        return self.on_save(self.signature)
    end

    return true
end

-- 取消
function SignatureEditor:cancel()
    if self.on_cancel then
        return self.on_cancel()
    end
    return true
end

-- 获取编辑模式
function SignatureEditor:get_mode()
    return self.mode
end

-- 设置编辑模式
function SignatureEditor:set_mode(mode)
    self.mode = mode
end

-- 验证内容
function SignatureEditor:validate()
    local content = self:get_content()

    if not content or #content == 0 then
        return false, "签名内容不能为空"
    end

    if #content > 10000 then
        return false, "签名内容过长"
    end

    -- 检查未解析的变量
    local unparsed = content:match("%{[^}]+}")
    if unparsed then
        return false, "存在未解析的变量: " .. unparsed
    end

    return true
end

SignatureEditor.MODE = EDIT_MODE

return SignatureEditor
