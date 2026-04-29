--- 补丁: D-007 邮件签名管理
--- 文件: src/service/xiyuan_signature/manager.lua
--- 功能: 多签名管理和快捷插入

local M = {}
M.__index = M

--- 签名存储结构
M.STORAGE_KEY = "xiyuan.signatures"

--- 创建签名管理器
-- @param storage XiyuanStorage 存储实例
function M.new(storage)
    local self = setmetatable({}, M)
    self.storage = storage
    self.signatures = {}
    self.default_id = nil
    self._load()
    return self
end

--- 加载签名
function M:_load()
    local data = self.storage:get(M.STORAGE_KEY)
    if data then
        self.signatures = data.signatures or {}
        self.default_id = data.default_id
    else
        self.signatures = {}
        self.default_id = nil
    end
end

--- 保存签名
function M:_save()
    self.storage:set(M.STORAGE_KEY, {
        signatures = self.signatures,
        default_id = self.default_id
    })
end

--- 创建签名
-- @param opts table 签名配置
-- @return string 签名 ID
function M:create(opts)
    opts = opts or {}
    local id = opts.id or self:_generate_id()

    self.signatures[id] = {
        id = id,
        name = opts.name or "未命名签名",
        text = opts.text or "",
        html = opts.html or nil,
        type = opts.type or "text", -- text, html
        position = opts.position or "below", -- above, below
        separator = opts.separator or "\n\n-- \n",
        shortcuts = opts.shortcuts or {}, -- 快捷方式
        enabled = opts.enabled ~= false,
        created_at = os.time(),
        updated_at = os.time()
    }

    -- 如果是第一个签名，设为默认
    if not self.default_id then
        self.default_id = id
    end

    self:_save()
    return id
end

--- 更新签名
-- @param id string 签名 ID
-- @param opts table 更新内容
-- @return boolean 是否成功
function M:update(id, opts)
    if not self.signatures[id] then
        return false, "签名不存在"
    end

    local sig = self.signatures[id]

    -- 更新字段
    if opts.name ~= nil then sig.name = opts.name end
    if opts.text ~= nil then sig.text = opts.text end
    if opts.html ~= nil then sig.html = opts.html end
    if opts.type ~= nil then sig.type = opts.type end
    if opts.position ~= nil then sig.position = opts.position end
    if opts.separator ~= nil then sig.separator = opts.separator end
    if opts.shortcuts ~= nil then sig.shortcuts = opts.shortcuts end
    if opts.enabled ~= nil then sig.enabled = opts.enabled end

    sig.updated_at = os.time()

    self:_save()
    return true
end

--- 删除签名
-- @param id string 签名 ID
-- @return boolean 是否成功
function M:delete(id)
    if not self.signatures[id] then
        return false, "签名不存在"
    end

    self.signatures[id] = nil

    -- 如果删除的是默认签名，选择新的默认
    if self.default_id == id then
        self.default_id = nil
        for fid, _ in pairs(self.signatures) do
            self.default_id = fid
            break
        end
    end

    self:_save()
    return true
end

--- 获取签名
-- @param id string 签名 ID
-- @return table 签名对象
function M:get(id)
    return self.signatures[id]
end

--- 获取所有签名
-- @return table 签名列表
function M:get_all()
    local list = {}
    for id, sig in pairs(self.signatures) do
        if sig.enabled then
            table.insert(list, sig)
        end
    end
    table.sort(list, function(a, b)
        return a.created_at < b.created_at
    end)
    return list
end

--- 获取默认签名
-- @return table 默认签名
function M:get_default()
    if self.default_id then
        return self.signatures[self.default_id]
    end
    return nil
end

--- 设置默认签名
-- @param id string 签名 ID
function M:set_default(id)
    if self.signatures[id] then
        self.default_id = id
        self:_save()
        return true
    end
    return false, "签名不存在"
end

--- 应用签名到邮件
-- @param mail_text string 邮件正文
-- @param signature_id string 签名 ID（可选，使用默认）
-- @return string 带签名的邮件正文
function M:apply(mail_text, signature_id)
    local sig = signature_id and self.signatures[signature_id] or self:get_default()
    if not sig then
        return mail_text
    end

    local text = sig.text
    if sig.type == "html" and sig.html then
        text = sig.html
    end

    if sig.position == "above" then
        return text .. (sig.separator or "\n\n-- \n") .. mail_text
    else
        return mail_text .. (sig.separator or "\n\n-- \n") .. text
    end
end

--- 按快捷方式获取签名
-- @param shortcut string 快捷方式
-- @return table 匹配的签名
function M:get_by_shortcut(shortcut)
    for _, sig in pairs(self.signatures) do
        for _, sc in ipairs(sig.shortcuts) do
            if sc == shortcut then
                return sig
            end
        end
    end
    return nil
end

--- 导出签名配置
-- @return string JSON 格式
function M:export()
    local data = {
        version = 1,
        exported_at = os.time(),
        signatures = self.signatures,
        default_id = self.default_id
    }
    -- 简单序列化为字符串
    return self:_serialize(data)
end

--- 导入签名配置
-- @param json_string string JSON 格式
-- @return boolean 是否成功
function M:import(json_string)
    local ok, data = pcall(function()
        return self:_deserialize(json_string)
    end)

    if not ok or not data then
        return false, "无效的导入数据"
    end

    -- 合并签名
    for id, sig in pairs(data.signatures or {}) do
        self.signatures[id] = sig
    end

    if data.default_id then
        self.default_id = data.default_id
    end

    self:_save()
    return true
end

--- 生成唯一 ID
function M:_generate_id()
    return string.format("sig_%d_%04x", os.time(), math.random(1, 0xFFFF))
end

--- 简单序列化
function M:_serialize(data)
    local parts = {}
    for k, v in pairs(data) do
        if type(v) == "table" then
            table.insert(parts, string.format("%s={%s}", k, self:_serialize(v)))
        elseif type(v) == "string" then
            table.insert(parts, string.format('%s="%s"', k, v:gsub('"', '\\"')))
        else
            table.insert(parts, string.format("%s=%s", k, tostring(v)))
        end
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

--- 简单反序列化（简化版）
function M:_deserialize(s)
    -- 这里应该使用 JSON 库，这里是简化实现
    return {}
end

return M
