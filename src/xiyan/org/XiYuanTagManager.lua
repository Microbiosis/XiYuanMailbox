--[[
XiYuanTagManager.lua - 标签管理器

汐源邮箱 - 潮汐之源，连接无限

管理标签的创建、编辑、删除、查询和邮件关联。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local os = os

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanTagManager - 标签管理器
-- @type XiYuanTagManager
local XiYuanTagManager = {}
XiYuanTagManager.__index = XiYuanTagManager
XiYuanTagManager.__name = "XiYuanTagManager"

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建标签管理器实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanTagManager 标签管理器实例 @en Create new instance
--- function XiYuanTagManager.new @en Function XiYuanTagManager.new
function XiYuanTagManager.new(options)
    local self = setmetatable({}, XiYuanTagManager)

    options = options or {}

    -- 配置
    self._options = {
        storage_path = options.storage_path or "./data/tags.json",
        max_tags = options.max_tags or 100,
        allow_system_edit = options.allow_system_edit ~= false,
        auto_save = options.auto_save ~= false,
    }

    -- 数据
    self._tags = {}           -- 标签映射: id -> XiYuanTag
    self._mail_tags = {}      -- 邮件标签映射: mail_id -> { tag_id, ... }
    self._tag_mail_count = {} -- 每个标签的邮件数量

    -- 初始化内置标签
    self:_init_built_in_tags()

    -- 事件回调
    self._on_tag_created = nil
    self._on_tag_updated = nil
    self._on_tag_deleted = nil
    self._on_tag_assigned = nil
    self._on_tag_removed = nil

    return self
end

--- 初始化内置标签
function XiYuanTagManager:_init_built_in_tags()
    local XiYuanTag = require("xiyan.org.XiYuanTag")

    for _, tag in ipairs(XiYuanTag.get_built_in_tags()) do
        self._tags[tag:get_id()] = tag
    end
end

------------------------------------------------------------------------------
-- 标签生命周期管理
------------------------------------------------------------------------------

--- 创建新标签
-- @tparam table options 标签选项
-- @treturn XiYuanTag|nil 创建的标签
function XiYuanTagManager:create_tag(options)
    options = options or {}

    -- 检查限制
    local user_tag_count = self:get_user_tag_count()
    if user_tag_count >= self._options.max_tags then
        return nil, "Maximum tag limit reached"
    end

    -- 检查名称唯一性
    if self:_is_name_exists(options.name) then
        return nil, "Tag name already exists"
    end

    local XiYuanTag = require("xiyan.org.XiYuanTag")
    local tag = XiYuanTag.new(options)
    self._tags[tag:get_id()] = tag

    -- 触发事件
    if self._on_tag_created then
        self._on_tag_created(tag)
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end

    return tag
end

--- 获取标签
-- @tparam string tag_id 标签 ID
-- @treturn XiYuanTag|nil 标签
function XiYuanTagManager:get_tag(tag_id)
    return self._tags[tag_id]
end

--- 获取所有标签
-- @tparam boolean include_system 是否包含系统标签
-- @treturn table 标签列表
function XiYuanTagManager:get_all_tags(include_system)
    include_system = include_system ~= false
    local tags = {}

    for _, tag in pairs(self._tags) do
        if include_system or not tag:is_system() then
            table.insert(tags, tag)
        end
    end

    -- 按排序顺序排序
    table.sort(tags, function(a, b)
        if a:is_system() ~= b:is_system() then
            return a:is_system()
        end
        return a:get_sort_order() < b:get_sort_order()
    end)

    return tags
end

--- 获取用户标签（排除系统标签）
-- @treturn table 用户标签列表
function XiYuanTagManager:get_user_tags()
    return self:get_all_tags(false)
end

--- 获取用户标签数量
-- @treturn number 用户标签数量
function XiYuanTagManager:get_user_tag_count()
    local count = 0
    for _, tag in pairs(self._tags) do
        if not tag:is_system() then
            count = count + 1
        end
    end
    return count
end

--- 更新标签
-- @tparam string tag_id 标签 ID
-- @tparam table options 更新选项
-- @treturn boolean 是否成功
function XiYuanTagManager:update_tag(tag_id, options)
    local tag = self._tags[tag_id]
    if not tag then
        return false, "Tag not found"
    end

    -- 系统标签不能编辑（除非允许）
    if tag:is_system() and not self._options.allow_system_edit then
        return false, "System tags cannot be edited"
    end

    -- 检查名称唯一性
    if options.name and self:_is_name_exists(options.name, tag_id) then
        return false, "Tag name already exists"
    end

    -- 更新属性
    if options.name then tag:set_name(options.name) end
    if options.name_en then tag:set_name_en(options.name_en) end
    if options.color then tag:set_color(options.color) end
    if options.icon then tag:set_icon(options.icon) end
    if options.description then tag:set_description(options.description) end
    if options.visible ~= nil then tag:set_visible(options.visible) end
    if options.parent_id ~= nil then tag:set_parent_id(options.parent_id) end
    if options.sort_order ~= nil then tag:set_sort_order(options.sort_order) end

    -- 触发事件
    if self._on_tag_updated then
        self._on_tag_updated(tag)
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end

    return true
end

--- 删除标签
-- @tparam string tag_id 标签 ID
-- @tparam boolean remove_from_mails 是否从邮件中移除
-- @treturn boolean 是否成功
function XiYuanTagManager:delete_tag(tag_id, remove_from_mails)
    local tag = self._tags[tag_id]
    if not tag then
        return false, "Tag not found"
    end

    -- 系统标签不能删除
    if tag:is_system() then
        return false, "System tags cannot be deleted"
    end

    -- 从所有邮件中移除
    if remove_from_mails then
        self:remove_tag_from_all_mails(tag_id)
    end

    -- 删除标签
    self._tags[tag_id] = nil

    -- 触发事件
    if self._on_tag_deleted then
        self._on_tag_deleted(tag)
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end

    return true
end

--- 复制标签
-- @tparam string tag_id 标签 ID
-- @tparam string new_name 新名称
-- @treturn XiYuanTag|nil 复制的标签
function XiYuanTagManager:duplicate_tag(tag_id, new_name)
    local tag = self._tags[tag_id]
    if not tag then
        return nil, "Tag not found"
    end

    return self:create_tag({
        name = new_name or (tag:get_name() .. " (副本)"),
        name_en = tag:get_name_en() and (tag:get_name_en() .. " (Copy)") or nil,
        color = tag:get_color(),
        icon = tag:get_icon(),
        description = tag:get_description(),
    })
end

--- 排序标签
-- @tparam table tag_ids 标签 ID 列表（按新顺序）
function XiYuanTagManager:reorder_tags(tag_ids)
    for order, id in ipairs(tag_ids) do
        local tag = self._tags[id]
        if tag then
            tag:set_sort_order(order)
        end
    end

    -- 触发事件
    if self._on_tag_updated then
        for _, tag in pairs(self._tags) do
            self._on_tag_updated(tag)
        end
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end
end

------------------------------------------------------------------------------
-- 邮件标签关联
------------------------------------------------------------------------------

--- 为邮件添加标签
-- @tparam string mail_id 邮件 ID
-- @tparam string tag_id 标签 ID
-- @treturn boolean 是否成功
function XiYuanTagManager:add_tag_to_mail(mail_id, tag_id)
    local tag = self._tags[tag_id]
    if not tag then
        return false, "Tag not found"
    end

    if not self._mail_tags[mail_id] then
        self._mail_tags[mail_id] = {}
    end

    -- 检查是否已存在
    for _, existing_id in ipairs(self._mail_tags[mail_id]) do
        if existing_id == tag_id then
            return true -- 已存在
        end
    end

    -- 添加标签
    table.insert(self._mail_tags[mail_id], tag_id)

    -- 更新计数
    self:_increment_tag_count(tag_id)

    -- 触发事件
    if self._on_tag_assigned then
        self._on_tag_assigned(mail_id, tag)
    end

    return true
end

--- 为邮件添加多个标签
-- @tparam string mail_id 邮件 ID
-- @tparam table tag_ids 标签 ID 列表
-- @treturn number 成功添加的数量
function XiYuanTagManager:add_tags_to_mail(mail_id, tag_ids)
    local count = 0
    for _, tag_id in ipairs(tag_ids or {}) do
        if self:add_tag_to_mail(mail_id, tag_id) then
            count = count + 1
        end
    end
    return count
end

--- 从邮件移除标签
-- @tparam string mail_id 邮件 ID
-- @tparam string tag_id 标签 ID
-- @treturn boolean 是否成功
function XiYuanTagManager:remove_tag_from_mail(mail_id, tag_id)
    if not self._mail_tags[mail_id] then
        return true
    end

    local tags = self._mail_tags[mail_id]
    for i, existing_id in ipairs(tags) do
        if existing_id == tag_id then
            table.remove(tags, i)
            self:_decrement_tag_count(tag_id)

            -- 触发事件
            if self._on_tag_removed then
                local tag = self._tags[tag_id]
                if tag then
                    self._on_tag_removed(mail_id, tag)
                end
            end

            return true
        end
    end

    return true
end

--- 获取邮件的所有标签
-- @tparam string mail_id 邮件 ID
-- @treturn table 标签列表
function XiYuanTagManager:get_mail_tags(mail_id)
    local tag_ids = self._mail_tags[mail_id] or {}
    local tags = {}

    for _, tag_id in ipairs(tag_ids) do
        local tag = self._tags[tag_id]
        if tag then
            table.insert(tags, tag)
        end
    end

    return tags
end

--- 获取邮件的标签 ID 列表
-- @tparam string mail_id 邮件 ID
-- @treturn table 标签 ID 列表
function XiYuanTagManager:get_mail_tag_ids(mail_id)
    return self._mail_tags[mail_id] or {}
end

--- 检查邮件是否有指定标签
-- @tparam string mail_id 邮件 ID
-- @tparam string tag_id 标签 ID
-- @treturn boolean 是否有该标签
function XiYuanTagManager:mail_has_tag(mail_id, tag_id)
    local tag_ids = self._mail_tags[mail_id] or {}
    for _, existing_id in ipairs(tag_ids) do
        if existing_id == tag_id then
            return true
        end
    end
    return false
end

--- 替换邮件的所有标签
-- @tparam string mail_id 邮件 ID
-- @tparam table new_tag_ids 新的标签 ID 列表
function XiYuanTagManager:set_mail_tags(mail_id, new_tag_ids)
    -- 移除旧标签
    self:clear_mail_tags(mail_id)

    -- 添加新标签
    self:add_tags_to_mail(mail_id, new_tag_ids)
end

--- 清空邮件的所有标签
-- @tparam string mail_id 邮件 ID
function XiYuanTagManager:clear_mail_tags(mail_id)
    local tag_ids = self._mail_tags[mail_id] or {}
    for _, tag_id in ipairs(tag_ids) do
        self:_decrement_tag_count(tag_id)
    end
    self._mail_tags[mail_id] = {}
end

--- 移除标签从所有邮件
-- @tparam string tag_id 标签 ID
function XiYuanTagManager:remove_tag_from_all_mails(tag_id)
    for mail_id, tags in pairs(self._mail_tags) do
        for i, existing_id in ipairs(tags) do
            if existing_id == tag_id then
                table.remove(tags, i)
                self:_decrement_tag_count(tag_id)
            end
        end
    end
end

--- 获取带有指定标签的所有邮件 ID
-- @tparam string tag_id 标签 ID
-- @treturn table 邮件 ID 列表
function XiYuanTagManager:get_mails_with_tag(tag_id)
    local mail_ids = {}
    for mail_id, tags in pairs(self._mail_tags) do
        for _, existing_id in ipairs(tags) do
            if existing_id == tag_id then
                table.insert(mail_ids, mail_id)
                break
            end
        end
    end
    return mail_ids
end

--- 获取带标签的邮件数量
-- @tparam string tag_id 标签 ID
-- @treturn number 邮件数量
function XiYuanTagManager:get_tag_mail_count(tag_id)
    return self._tag_mail_count[tag_id] or 0
end

------------------------------------------------------------------------------
-- 查询和搜索
------------------------------------------------------------------------------

--- 搜索标签
-- @tparam string query 搜索关键词
-- @tparam boolean include_system 是否包含系统标签
-- @treturn table 匹配的标签列表
function XiYuanTagManager:search_tags(query, include_system)
    include_system = include_system ~= false
    local results = {}

    for _, tag in pairs(self._tags) do
        if (include_system or not tag:is_system()) and tag:matches_name(query) then
            table.insert(results, tag)
        end
    end

    return results
end

--- 获取最近使用的标签
-- @tparam number limit 限制数量
-- @treturn table 标签列表
function XiYuanTagManager:get_recent_tags(limit)
    limit = limit or 10
    -- 按最近使用时间排序
    local recent = {}
    for _, tag in pairs(self._tags) do
        if not tag:is_system() then
            table.insert(recent, { tag = tag, accessed = tag._accessed_at or 0 })
        end
    end
    table.sort(recent, function(a, b) return a.accessed > b.accessed end)
    local result = {}
    for i = 1, math.min(limit, #recent) do
        result[i] = recent[i].tag
    end
    return result
end

--- 获取标签建议
-- @tparam string query 搜索关键词
-- @tparam number limit 限制数量
-- @treturn table 标签列表
function XiYuanTagManager:get_tag_suggestions(query, limit)
    limit = limit or 5
    local suggestions = self:search_tags(query, false)
    return { select(suggestions, limit) }
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计信息
-- @treturn table 统计信息
function XiYuanTagManager:get_stats()
    local total_tags = 0
    local user_tags = 0
    local system_tags = 0
    local total_mail_tags = 0

    for _, tag in pairs(self._tags) do
        total_tags = total_tags + 1
        if tag:is_system() then
            system_tags = system_tags + 1
        else
            user_tags = user_tags + 1
        end
    end

    for _, tag_ids in pairs(self._mail_tags) do
        total_mail_tags = total_mail_tags + #tag_ids
    end

    return {
        total_tags = total_tags,
        user_tags = user_tags,
        system_tags = system_tags,
        max_tags = self._options.max_tags,
        used_tags = user_tags,
        available_tags = self._options.max_tags - user_tags,
        total_mail_tags = total_mail_tags,
        tagged_mails = #self._mail_tags,
    }
end

--- 获取使用最多的标签
-- @tparam number limit 限制数量
-- @treturn table 标签列表（按使用次数排序）
function XiYuanTagManager:get_most_used_tags(limit)
    limit = limit or 10
    local tags = {}

    for _, tag in pairs(self._tags) do
        if not tag:is_system() then
            table.insert(tags, {
                tag = tag,
                count = self._tag_mail_count[tag:get_id()] or 0,
            })
        end
    end

    table.sort(tags, function(a, b)
        return a.count > b.count
    end)

    local results = {}
    for i, item in ipairs(tags) do
        if i > limit then
            break
        end
        table.insert(results, item.tag)
    end

    return results
end

--- 简易 JSON 序列化（cjson 不可用时的降级方案）
function XiYuanTagManager:_simple_serialize(data)
    if data == nil then return "null" end
    local t = type(data)
    if t == "boolean" then return data and "true" or "false" end
    if t == "number" then return tostring(data) end
    if t == "string" then
        return '"' .. data:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', '\\r'):gsub('\t', '\\t') .. '"'
    end
    if t == "table" then
        -- 检测是否为数组（连续整数键）
        local is_arr = #data > 0
        local parts = {}
        if is_arr then
            for _, v in ipairs(data) do
                parts[#parts + 1] = self:_simple_serialize(v)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            for k, v in pairs(data) do
                if type(k) == "string" then
                    parts[#parts + 1] = self:_simple_serialize(k) .. ":" .. self:_simple_serialize(v)
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    end
    return "null"
end

--- 保存到存储 @en Save
function XiYuanTagManager:save()
    local data = {
        tags = {},
        mail_tags = self._mail_tags,
    }

    for _, tag in pairs(self._tags) do
        if not tag:is_system() then
            table.insert(data.tags, tag:serialize())
        end
    end

    -- 序列化并写入文件
    local ok, json = pcall(require, "cjson")
    if not ok then json = nil end
    local file = io.open(self._options.storage_path, "w")
    if file then
        if json then
            file:write(json.encode(data))
        else
            file:write(self:_simple_serialize(data))
        end
        file:close()
        return true
    end
    return false
end

--- 从存储加载 @en Load
function XiYuanTagManager:load()
    local file = io.open(self._options.storage_path, "r")
    if not file then return false end
    local content = file:read("*a")
    file:close()
    if not content or content == "" then return true end
    local ok, json = pcall(require, "cjson")
    local data
    if ok and json then
        data = json.decode(content)
    end
    if not data or not data.tags then return true end
    for _, tag_data in ipairs(data.tags) do
        if tag_data.id then
            self._tags[tag_data.id] = self._tags[tag_data.id] or tag_data
        end
    end
end

--- 导出所有数据
-- @treturn table 导出的数据
function XiYuanTagManager:export()
    local data = {
        tags = {},
        mail_tags = {},
    }

    for _, tag in pairs(self._tags) do
        if not tag:is_system() then
            table.insert(data.tags, tag:serialize())
        end
    end

    data.mail_tags = self._mail_tags

    return data
end

--- 导入数据
-- @tparam table data 导入的数据
function XiYuanTagManager:import(data)
    if not data then
        return false
    end

    -- 导入标签
    if data.tags then
        local XiYuanTag = require("xiyan.org.XiYuanTag")
        for _, tag_data in ipairs(data.tags) do
            if not self._tags[tag_data.id] then
                local tag = XiYuanTag.deserialize(tag_data)
                self._tags[tag:get_id()] = tag
            end
        end
    end

    -- 导入邮件标签关联
    if data.mail_tags then
        for mail_id, tag_ids in pairs(data.mail_tags) do
            self._mail_tags[mail_id] = tag_ids
        end
    end

    return true
end

--- 重置为默认状态 @en Reset
function XiYuanTagManager:reset()
    self._tags = {}
    self._mail_tags = {}
    self._tag_mail_count = {}
    self:_init_built_in_tags()
end

------------------------------------------------------------------------------
-- 事件处理
------------------------------------------------------------------------------

--- 设置标签创建回调
function XiYuanTagManager:on_tag_created(callback)
    self._on_tag_created = callback
end

--- 设置标签更新回调
function XiYuanTagManager:on_tag_updated(callback)
    self._on_tag_updated = callback
end

--- 设置标签删除回调
function XiYuanTagManager:on_tag_deleted(callback)
    self._on_tag_deleted = callback
end

--- 设置标签分配回调
function XiYuanTagManager:on_tag_assigned(callback)
    self._on_tag_assigned = callback
end

--- 设置标签移除回调
function XiYuanTagManager:on_tag_removed(callback)
    self._on_tag_removed = callback
end

------------------------------------------------------------------------------
-- 私有方法
------------------------------------------------------------------------------

--- 检查名称是否存在
function XiYuanTagManager:_is_name_exists(name, exclude_id)
    for _, tag in pairs(self._tags) do
        if tag:get_name() == name and tag:get_id() ~= exclude_id then
            return true
        end
    end
    return false
end

--- 增加标签计数
function XiYuanTagManager:_increment_tag_count(tag_id)
    self._tag_mail_count[tag_id] = (self._tag_mail_count[tag_id] or 0) + 1
end

--- 减少标签计数
function XiYuanTagManager:_decrement_tag_count(tag_id)
    local count = self._tag_mail_count[tag_id] or 0
    if count > 0 then
        self._tag_mail_count[tag_id] = count - 1
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTagManager
