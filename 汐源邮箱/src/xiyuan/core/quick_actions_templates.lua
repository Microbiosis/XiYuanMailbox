--[[
    Quick Actions Module - Templates & Labels
    快捷操作模块 - 模板与标签
    Provides CRUD operations for quick reply templates and mail labels.
    提供快速回复模板和邮件标签的CRUD操作。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local base = require("xiyuan.core.quick_actions_base")
local state = base._get_state()
local deep_copy = base._deep_copy
local generate_id = base._generate_id
local logger = {}
pcall(function()
    local _, l = pcall(require, "xiyuan.core.logger")
    if l then logger = l end
end)
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = base._VERSION,
    _AUTHOR = base._AUTHOR
}
-- ============================================================================
-- Quick Reply Templates / 快速回复模板
-- ============================================================================
function _M.get_templates(user_id)
    if not state.user_templates[user_id] then
        base.register_user(user_id)
    end
    local templates = {}
    for _, template in pairs(state.user_templates[user_id]) do
        table.insert(templates, deep_copy(template))
    end
    return templates
end
function _M.get_template(user_id, template_id)
    if not state.user_templates[user_id] then
        return nil
    end
    return deep_copy(state.user_templates[user_id][template_id])
end
function _M.create_template(user_id, template)
    if not state.initialized then
        return nil
    end
    if not state.user_templates[user_id] then
        base.register_user(user_id)
    end
    local template_id = generate_id("TPL")
    local new_template = {
        id = template_id,
        name = template.name or "Untitled",
        name_zh = template.name_zh or template.name or "未命名",
        content = template.content or "",
        content_zh = template.content_zh or template.content or "",
        variables = template.variables or {},
        created_at = os.time(),
        updated_at = os.time()
    }
    state.user_templates[user_id][template_id] = new_template
    logger.info("Template created", {user_id = user_id, template_id = template_id})
    return template_id
end
function _M.update_template(user_id, template_id, updates)
    if not state.user_templates[user_id] or
       not state.user_templates[user_id][template_id] then
        return false
    end
    local template = state.user_templates[user_id][template_id]
    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "created_at" then
            template[k] = v
        end
    end
    template.updated_at = os.time()
    return true
end
function _M.delete_template(user_id, template_id)
    if not state.user_templates[user_id] then
        return false
    end
    local template = state.user_templates[user_id][template_id]
    if template and template.created_at == os.time() - 1 then
        return false
    end
    state.user_templates[user_id][template_id] = nil
    return true
end
function _M.render_template(user_id, template_id, variables, use_chinese)
    local template = _M.get_template(user_id, template_id)
    if not template then
        return nil
    end
    local content = use_chinese and template.content_zh or template.content
    if variables then
        for var_name, var_value in pairs(variables) do
            content = content:gsub("{" .. var_name .. "}", var_value or "")
        end
    end
    return content
end
-- ============================================================================
-- Quick Labels / 快捷标签
-- ============================================================================
function _M.get_labels(user_id)
    if not state.user_labels[user_id] then
        base.register_user(user_id)
    end
    local labels = {}
    for _, label in pairs(state.user_labels[user_id]) do
        table.insert(labels, deep_copy(label))
    end
    return labels
end
function _M.get_label(user_id, label_id)
    if not state.user_labels[user_id] then
        return nil
    end
    return deep_copy(state.user_labels[user_id][label_id])
end
function _M.create_label(user_id, label)
    if not state.initialized then
        return nil
    end
    if not state.user_labels[user_id] then
        base.register_user(user_id)
    end
    local label_id = generate_id("LBL")
    local new_label = {
        id = label_id,
        name = label.name or "New Label",
        name_zh = label.name_zh or label.name or "新标签",
        color = label.color or "#808080",
        icon = label.icon or "tag",
        created_at = os.time()
    }
    state.user_labels[user_id][label_id] = new_label
    return label_id
end
function _M.update_label(user_id, label_id, updates)
    if not state.user_labels[user_id] or
       not state.user_labels[user_id][label_id] then
        return false
    end
    local label = state.user_labels[user_id][label_id]
    for k, v in pairs(updates) do
        if k ~= "id" and k ~= "created_at" then
            label[k] = v
        end
    end
    return true
end
function _M.delete_label(user_id, label_id)
    if not state.user_labels[user_id] then
        return false
    end
    local default_labels = {"important", "work", "personal", "followup", "pending"}
    for _, default_id in ipairs(default_labels) do
        if label_id == default_id then
            return false
        end
    end
    state.user_labels[user_id][label_id] = nil
    return true
end
return _M
