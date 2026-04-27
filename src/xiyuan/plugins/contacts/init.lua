--[[
    Contacts Module - 通讯录模块
    Provides vCard format address book management with parsing, creating, searching, autocomplete
    参考: RFC 2426 (vCard)
]]
local _M = {}
_M.__index = _M
-- ============================================================================
-- 唯一 ID 生成器
-- ============================================================================
local function generate_uid()
    local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
    local seed = os.time() + math.random(1, 1000000)
    math.randomseed(seed)
    local result = {}
    for i = 1, #template do
        local c = template:sub(i, i)
        if c == "x" then
            result[i] = string.format("%x", math.random(0, 15))
        elseif c == "y" then
            result[i] = string.format("%x", math.random(8, 11))
        else
            result[i] = c
        end
    end
    return table.concat(result)
end
-- ============================================================================
-- vCard 编解码工具
-- ============================================================================
--- 处理行折叠
local function unfold_line(line)
    return line:gsub("\r\n%s+", ""):gsub("\n%s+", ""):gsub("\r%s+", "")
end
--- 解码 vCard 值
local function decode_vcard_value(value)
    if not value then return "" end
    -- 解码 quoted-printable
    if value:find("=") then
        value = value:gsub("=([0-9A-Fa-f][0-9A-Fa-f])", function(h)
            return string.char(tonumber(h, 16))
        end)
        value = value:gsub("=\r?\n", "")
    end
    -- 解码特殊字符
    value = value
        :gsub("\\n", "\n")
        :gsub("\\,", ",")
        :gsub("\\;", ";")
        :gsub("\\\\", "\\")
    return value
end
--- 编码 vCard 值
local function encode_vcard_value(value)
    if not value then return "" end
    return value
        :gsub("\\", "\\\\")
        :gsub(",", "\\,")
        :gsub(";", "\\;")
        :gsub("\n", "\\n")
end
--- 解析 vCard 属性行
local function parse_property(line)
    if not line or line == "" then
        return nil
    end

    line = unfold_line(line)

    local pos = line:find(":")
    if not pos then
        return nil
    end

    local prop_part = line:sub(1, pos - 1)
    local value = line:sub(pos + 1)

    -- 解析属性名和参数
    local parts = {}
    for part in prop_part:gmatch("[^;]+") do
        table.insert(parts, part)
    end

    local prop_name = parts[1]
    local params = {}

    for i = 2, #parts do
        local param = parts[i]
        local eq_pos = param:find("=")
        if eq_pos then
            local param_name = param:sub(1, eq_pos - 1):upper()
            local param_value = param:sub(eq_pos + 1)
            params[param_name] = param_value
        else
            params[param:upper()] = true
        end
    end

    return {
        name = prop_name:upper(),
        params = params,
        value = decode_vcard_value(value)
    }
end
-- ============================================================================
-- Contacts 类
-- ============================================================================
--- 创建通讯录实例
function _M.new(data)
    local instance = setmetatable({}, _M)
    instance:_init(data)
    return instance
end
--- 初始化
function _M:_init(data)
    self.contacts = {}           -- 联系人列表
    self._index_by_email = {}    -- 邮箱索引
    self._index_by_name = {}     -- 姓名索引

    if data and data.contacts then
        for _, contact in ipairs(data.contacts) do
            self:add_contact(contact)
        end
    end
end
--- 生成唯一标识
function _M.generate_uid()
    return generate_uid()
end
--- 解析单个 vCard
function _M:parse(vcard_content)
    if not vcard_content then
        return nil, "vCard 内容不能为空"
    end

    -- 预处理
    local content = vcard_content
        :gsub("\r\n", "\n")
        :gsub("\r", "\n")

    -- 检查基本结构
    if not content:upper():find("BEGIN:VCARD") then
        return nil, "无效的 vCard：缺少 BEGIN:VCARD"
    end
    if not content:upper():find("END:VCARD") then
        return nil, "无效的 vCard：缺少 END:VCARD"
    end

    -- 提取 vCard 内容
    local lines = {}
    for line in content:gmatch("[^\n]+") do
        local trimmed = line:gsub("[\r\n]+$", "")
        if trimmed ~= "" and not trimmed:upper():find("^BEGIN:VCARD")
           and not trimmed:upper():find("^END:VCARD")
           and not trimmed:upper():find("^VERSION") then
            table.insert(lines, trimmed)
        end
    end

    -- 创建联系人对象
    local contact = self:create_empty_contact()

    -- 解析每行
    for _, line in ipairs(lines) do
        local prop = parse_property(line)
        if prop then
            self._parse_property(contact, prop)
        end
    end

    -- 如果没有 UID，生成一个
    if contact.uid == "" then
        contact.uid = self:generate_uid()
    end

    -- 如果没有姓名但有格式化姓名
    if contact.name == "" and contact._formatted_name then
        contact.name = contact._formatted_name
    end

    return contact
end
--- 创建空联系人
function _M.create_empty_contact()
    return {
        uid = "",
        name = "",
        emails = {},
        phones = {},
        organization = "",
        notes = "",
        categories = {},
        addresses = {},
        url = "",
        title = "",
        nickname = "",
        birthday = "",
        _formatted_name = ""
    }
end
--- 解析 vCard 属性
function _M._parse_property(prop, contact)
    local name = prop.name
    local value = prop.value
    local params = prop.params

    if name == "FN" then
        contact.name = value
        contact._formatted_name = value
    elseif name == "N" then
        local parts = {}
        for part in value:gmatch("[^;]+") do
            table.insert(parts, part)
        end
        if contact.name == "" then
            local family = parts[2] or ""
            local given = parts[1] or ""
            contact.name = given .. family
        end
    elseif name == "EMAIL" then
        local email_type = params.TYPE or "INTERNET"
        table.insert(contact.emails, {
            address = value,
            type = email_type:lower()
        })
    elseif name == "TEL" then
        local phone_type = params.TYPE or "CELL"
        table.insert(contact.phones, {
            number = value,
            type = phone_type:lower()
        })
    elseif name == "ORG" then
        contact.organization = value
    elseif name == "NOTE" then
        contact.notes = value
    elseif name == "CATEGORIES" then
        for cat in value:gmatch("[^,]+") do
            table.insert(contact.categories, cat:gsub("^%s+", ""):gsub("%s+$", ""))
        end
    elseif name == "ADR" then
        local address = {
            type = params.TYPE or "HOME",
            street = "",
            city = "",
            region = "",
            postal_code = "",
            country = ""
        }
        local parts = {}
        for part in value:gmatch("[^;]+") do
            table.insert(parts, part)
        end
        address.street = parts[3] or ""
        address.city = parts[4] or ""
        address.region = parts[5] or ""
        address.postal_code = parts[6] or ""
        address.country = parts[7] or ""
        table.insert(contact.addresses, address)
    elseif name == "URL" then
        contact.url = value
    elseif name == "TITLE" then
        contact.title = value
    elseif name == "NICKNAME" then
        contact.nickname = value
    elseif name == "BDAY" then
        contact.birthday = value
    elseif name == "UID" then
        contact.uid = value
    end
end
--- 创建新联系人
function _M:create(data)
    local contact = self:create_empty_contact()
    contact.uid = data.uid or self:generate_uid()
    contact.name = data.name or ""
    contact._formatted_name = contact.name
    contact.organization = data.organization or ""
    contact.notes = data.notes or ""
    contact.title = data.title or ""
    contact.nickname = data.nickname or ""
    contact.birthday = data.birthday or ""
    contact.url = data.url or ""

    -- 邮箱
    if data.emails then
        for _, email in ipairs(data.emails) do
            if type(email) == "string" then
                table.insert(contact.emails, { address = email, type = "internet" })
            else
                table.insert(contact.emails, email)
            end
        end
    elseif data.email then
        table.insert(contact.emails, { address = data.email, type = "internet" })
    end

    -- 电话
    if data.phones then
        for _, phone in ipairs(data.phones) do
            if type(phone) == "string" then
                table.insert(contact.phones, { number = phone, type = "cell" })
            else
                table.insert(contact.phones, phone)
            end
        end
    elseif data.phone then
        table.insert(contact.phones, { number = data.phone, type = "cell" })
    end

    -- 地址
    if data.addresses then
        for _, addr in ipairs(data.addresses) do
            table.insert(contact.addresses, addr)
        end
    end

    -- 分类
    if data.categories then
        for _, cat in ipairs(data.categories) do
            table.insert(contact.categories, cat)
        end
    end

    return contact
end
--- 添加联系人
function _M:add_contact(contact)
    if not contact then return false end

    -- 更新索引
    for _, email_entry in ipairs(contact.emails or {}) do
        self._index_by_email[email_entry.address:lower()] = contact
    end

    if contact.name and contact.name ~= "" then
        local name_lower = contact.name:lower()
        if not self._index_by_name[name_lower] then
            self._index_by_name[name_lower] = {}
        end
        table.insert(self._index_by_name[name_lower], contact)
    end

    table.insert(self.contacts, contact)
    return true
end
--- 移除联系人
function _M:remove_contact(uid)
    for i, contact in ipairs(self.contacts) do
        if contact.uid == uid then
            table.remove(self.contacts, i)
            -- 清理索引
            for _, email_entry in ipairs(contact.emails or {}) do
                self._index_by_email[email_entry.address:lower()] = nil
            end
            if contact.name then
                local name_lower = contact.name:lower()
                if self._index_by_name[name_lower] then
                    local new_list = {}
                    for _, c in ipairs(self._index_by_name[name_lower]) do
                        if c.uid ~= uid then
                            table.insert(new_list, c)
                        end
                    end
                    if #new_list == 0 then
                        self._index_by_name[name_lower] = nil
                    else
                        self._index_by_name[name_lower] = new_list
                    end
                end
            end
            return true
        end
    end
    return false
end
--- 获取联系人
function _M:get_contact(uid)
    for _, contact in ipairs(self.contacts) do
        if contact.uid == uid then
            return contact
        end
    end
    return nil
end
--- 转换为 vCard 格式
function _M.to_vcard(contact)
    local lines = {
        "BEGIN:VCARD",
        "VERSION:3.0"
    }

    -- UID
    if contact.uid and contact.uid ~= "" then
        table.insert(lines, "UID:" .. contact.uid)
    end

    -- 姓名
    if contact.name and contact.name ~= "" then
        table.insert(lines, "FN:" .. encode_vcard_value(contact.name))
        -- 拆分姓名
        -- luacheck: ignore 311
        local family, given_name = "", ""
        local space_pos = contact.name:find(" ")
        if space_pos then
            given_name = contact.name:sub(1, space_pos - 1)
            family = contact.name:sub(space_pos + 1)
        else
            given_name = contact.name
        end
        table.insert(lines, "N:" .. family .. ";" .. given_name .. ";;;")
    end

    -- 昵称
    if contact.nickname and contact.nickname ~= "" then
        table.insert(lines, "NICKNAME:" .. encode_vcard_value(contact.nickname))
    end

    -- 邮箱
    for _, email_entry in ipairs(contact.emails or {}) do
        local email_line = "EMAIL"
        if email_entry.type then
            email_line = email_line .. ";TYPE=" .. email_entry.type:upper()
        end
        table.insert(lines, email_line .. ":" .. email_entry.address)
    end

    -- 电话
    for _, phone_entry in ipairs(contact.phones or {}) do
        local phone_line = "TEL"
        if phone_entry.type then
            phone_line = phone_line .. ";TYPE=" .. phone_entry.type:upper()
        end
        table.insert(lines, phone_line .. ":" .. phone_entry.number)
    end

    -- 组织
    if contact.organization and contact.organization ~= "" then
        table.insert(lines, "ORG:" .. encode_vcard_value(contact.organization))
    end

    -- 职位
    if contact.title and contact.title ~= "" then
        table.insert(lines, "TITLE:" .. encode_vcard_value(contact.title))
    end

    -- 地址
    for _, addr in ipairs(contact.addresses or {}) do
        local adr_line = "ADR"
        if addr.type then
            adr_line = adr_line .. ";TYPE=" .. addr.type:upper()
        end
        adr_line = adr_line .. ":;;"
        adr_line = adr_line .. encode_vcard_value(addr.street or "") .. ";"
        adr_line = adr_line .. encode_vcard_value(addr.city or "") .. ";"
        adr_line = adr_line .. encode_vcard_value(addr.region or "") .. ";"
        adr_line = adr_line .. encode_vcard_value(addr.postal_code or "") .. ";"
        adr_line = adr_line .. encode_vcard_value(addr.country or "")
        table.insert(lines, adr_line)
    end

    -- URL
    if contact.url and contact.url ~= "" then
        table.insert(lines, "URL:" .. contact.url)
    end

    -- 生日
    if contact.birthday and contact.birthday ~= "" then
        table.insert(lines, "BDAY:" .. contact.birthday)
    end

    -- 备注
    if contact.notes and contact.notes ~= "" then
        table.insert(lines, "NOTE:" .. encode_vcard_value(contact.notes))
    end

    -- 分类
    if contact.categories and #contact.categories > 0 then
        table.insert(lines, "CATEGORIES:" .. table.concat(contact.categories, ","))
    end

    table.insert(lines, "END:VCARD")

    return table.concat(lines, "\r\n")
end
--- 导出所有联系人为 vCard 文件
function _M:export_all()
    local lines = {}
    for _, contact in ipairs(self.contacts) do
        table.insert(lines, self:to_vcard(contact))
    end
    return table.concat(lines, "\r\n")
end
--- 从 vCard 文件导入
function _M:import_vcard(content)
    if not content then return 0 end

    local count = 0
    local vcards = {}

    -- 分割 vCard
    for vcard_content in content:gmatch("BEGIN:VCARD.-END:VCARD") do
        table.insert(vcards, vcard_content)
    end

    for _, vcard_content in ipairs(vcards) do
        local contact = self:parse(vcard_content)
        if contact then
            self:add_contact(contact)
            count = count + 1
        end
    end

    return count
end
--- 搜索联系人
function _M:search(query)
    if not query or query == "" then
        return self.contacts
    end

    query = query:lower()
    local results = {}

    for _, contact in ipairs(self.contacts) do
        local matched = false

        -- 匹配姓名
        if contact.name and contact.name:lower():find(query, 1, true) then
            matched = true
        end

        -- 匹配昵称
        if not matched and contact.nickname and contact.nickname:lower():find(query, 1, true) then
            matched = true
        end

        -- 匹配邮箱
        if not matched then
            for _, email_entry in ipairs(contact.emails or {}) do
                if email_entry.address:lower():find(query, 1, true) then
                    matched = true
                    break
                end
            end
        end

        -- 匹配组织
        if not matched and contact.organization and contact.organization:lower():find(query, 1, true) then
            matched = true
        end

        if matched then
            table.insert(results, contact)
        end
    end

    return results
end
--- 按邮箱查找
function _M:find_by_email(email)
    if not email then return nil end
    return self._index_by_email[email:lower()]
end
--- 自动补全
function _M:autocomplete(query, max_results)
    max_results = max_results or 10

    if not query or query == "" then
        return {}
    end

    query = query:lower()
    local results = {}

    for _, contact in ipairs(self.contacts) do
        -- 匹配邮箱
        for _, email_entry in ipairs(contact.emails or {}) do
            if email_entry.address:lower():find(query, 1, true) then
                table.insert(results, {
                    type = "email",
                    value = email_entry.address,
                    display = contact.name or email_entry.address,
                    contact = contact
                })
            end
        end

        -- 匹配姓名
        if contact.name then
            local name_lower = contact.name:lower()
            if name_lower:find(query, 1, true) then
                -- 检查是否已添加（避免重复）
                local already_added = false
                for _, r in ipairs(results) do
                    if r.type == "name" and r.value == contact.name then
                        already_added = true
                        break
                    end
                end
                if not already_added then
                    local first_email = ""
                    if contact.emails and #contact.emails > 0 then
                        first_email = " <" .. contact.emails[1].address .. ">"
                    end
                    table.insert(results, {
                        type = "name",
                        value = contact.name,
                        display = contact.name .. first_email,
                        contact = contact
                    })
                end
            end
        end

        -- 限制结果数量
        if #results >= max_results then
            break
        end
    end

    return results
end
--- 获取统计信息
function _M:stats()
    local stats = {
        total = #self.contacts,
        with_email = 0,
        with_phone = 0,
        with_org = 0,
        categories = {}
    }

    for _, contact in ipairs(self.contacts) do
        if contact.emails and #contact.emails > 0 then
            stats.with_email = stats.with_email + 1
        end
        if contact.phones and #contact.phones > 0 then
            stats.with_phone = stats.with_phone + 1
        end
        if contact.organization and contact.organization ~= "" then
            stats.with_org = stats.with_org + 1
        end

        for _, cat in ipairs(contact.categories or {}) do
            stats.categories[cat] = (stats.categories[cat] or 0) + 1
        end
    end

    return stats
end
return _M
