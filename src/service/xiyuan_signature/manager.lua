--[[
  xiyuan_signature/manager.lua - 签名管理器

  管理多个签名，支持按账户/文件夹/场景自动切换
]]

local Signature = {}
Signature.__index = Signature

-- 签名类型
local SIG_TYPE = {
    TEXT = "text",
    HTML = "html",
    MARKDOWN = "markdown",
}

-- 签名
function Signature.new(config)
    local self = setmetatable({}, Signature)
    self.id = config.id
    self.name = config.name or "Untitled"
    self.content = config.content or ""
    self.type = config.type or SIG_TYPE.TEXT
    self.is_default = config.is_default or false
    self.account_id = config.account_id
    self.folder = config.folder
    self.scenario = config.scenario
    self.created_at = config.created_at or os.time()
    self.updated_at = config.updated_at or os.time()
    return self
end

-- 渲染签名
function Signature:render(format)
    format = format or self.type
    if format == SIG_TYPE.HTML then
        return self:_render_html()
    elseif format == SIG_TYPE.MARKDOWN then
        return self:_render_markdown()
    else
        return self.content
    end
end

function Signature:_render_html()
    if self.type == SIG_TYPE.HTML then
        return self.content
    end
    -- 简单文本转 HTML
    return self.content
        :gsub("&", "&amp;")
        :gsub("<", "&lt;")
        :gsub(">", "&gt;")
        :gsub("\n", "<br>")
end

function Signature:_render_markdown()
    if self.type == SIG_TYPE.MARKDOWN then
        return self.content
    end
    return self.content
end

-- 验证签名
function Signature:validate()
    if not self.name or #self.name == 0 then
        return false, "签名名称不能为空"
    end
    if not self.content or #self.content == 0 then
        return false, "签名内容不能为空"
    end
    if #self.content > 10000 then
        return false, "签名内容过长（最大 10000 字符）"
    end
    return true
end

-- 更新内容
function Signature:update(content)
    self.content = content
    self.updated_at = os.time()
end

-- 签名管理器
local SignatureManager = {}
SignatureManager.__index = SignatureManager

function SignatureManager.new(config)
    local self = setmetatable({}, SignatureManager)
    self.signatures = {}
    self.default_text = nil
    self.default_html = nil
    self.storage = config.storage
    return self
end

-- 添加签名
function SignatureManager:add(sig)
    local valid, err = sig:validate()
    if not valid then
        return false, err
    end

    -- 检查重复名称
    for _, s in ipairs(self.signatures) do
        if s.name == sig.name then
            return false, "签名名称已存在"
        end
    end

    table.insert(self.signatures, sig)

    -- 如果是默认签名
    if sig.is_default then
        if sig.type == SIG_TYPE.TEXT then
            self.default_text = sig
        else
            self.default_html = sig
        end
    end

    return true
end

-- 移除签名
function SignatureManager:remove(id)
    for i, sig in ipairs(self.signatures) do
        if sig.id == id then
            table.remove(self.signatures, i)
            return true
        end
    end
    return false
end

-- 获取签名
function SignatureManager:get(id)
    for _, sig in ipairs(self.signatures) do
        if sig.id == id then
            return sig
        end
    end
    return nil
end

-- 按账户获取
function SignatureManager:get_by_account(account_id)
    local result = {}
    for _, sig in ipairs(self.signatures) do
        if sig.account_id == account_id then
            table.insert(result, sig)
        end
    end
    return result
end

-- 按文件夹获取
function SignatureManager:get_by_folder(folder)
    local result = {}
    for _, sig in ipairs(self.signatures) do
        if sig.folder == folder then
            table.insert(result, sig)
        end
    end
    return result
end

-- 按场景获取
function SignatureManager:get_by_scenario(scenario)
    local result = {}
    for _, sig in ipairs(self.signatures) do
        if sig.scenario == scenario then
            table.insert(result, sig)
        end
    end
    return result
end

-- 智能选择签名
function SignatureManager:select(config)
    config = config or {}

    -- 1. 优先使用指定的签名
    if config.signature_id then
        local sig = self:get(config.signature_id)
        if sig then
            return sig
        end
    end

    -- 2. 按场景选择
    if config.scenario then
        local sigs = self:get_by_scenario(config.scenario)
        if #sigs > 0 then
            return sigs[1]
        end
    end

    -- 3. 按文件夹选择
    if config.folder then
        local sigs = self:get_by_folder(config.folder)
        if #sigs > 0 then
            return sigs[1]
        end
    end

    -- 4. 按账户选择
    if config.account_id then
        local sigs = self:get_by_account(config.account_id)
        if #sigs > 0 then
            return sigs[1]
        end
    end

    -- 5. 返回默认签名
    if config.format == SIG_TYPE.HTML and self.default_html then
        return self.default_html
    end
    if self.default_text then
        return self.default_text
    end

    return nil
end

-- 获取所有签名
function SignatureManager:get_all()
    return self.signatures
end

-- 设置默认签名
function SignatureManager:set_default(id, sig_type)
    for _, sig in ipairs(self.signatures) do
        sig.is_default = (sig.id == id and sig.type == sig_type)
    end

    if sig_type == SIG_TYPE.TEXT then
        self.default_text = self:get(id)
    else
        self.default_html = self:get(id)
    end
end

-- 创建预设签名
function SignatureManager.create_preset(name, content, sig_type)
    return Signature.new({
        id = "preset_" .. os.time(),
        name = name,
        content = content,
        type = sig_type or SIG_TYPE.TEXT,
        is_default = false,
    })
end

Signature.TYPE = SIG_TYPE
Signature.Manager = SignatureManager

return Signature
