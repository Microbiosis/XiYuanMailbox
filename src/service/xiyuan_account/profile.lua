---
--- 汐源邮箱账户服务 - 账户配置
--- 账户的偏好设置、界面配置、同步设置等
---

local xiyuan_account_profile = {}
local _M = xiyuan_account_profile

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Account Profile"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_config = require("xiyuan.xiyuan_config")
local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- 默认配置
-- ============================================

_M.DEFAULT_SETTINGS = {
    -- 界面设置
    ui = {
        theme = "auto",              -- auto/light/dark
        font_size = 14,
        font_family = "system",
        compact_view = false,
        show_icons = true,
        unread_badge = true,
        preview_pane = "right",     -- none/right/bottom
        conversation_mode = true,
    },

    -- 显示设置
    display = {
        date_format = "%Y-%m-%d %H:%M",
        time_format = "24h",
        timezone = "local",
        week_start = "monday",       -- sunday/monday
        language = "auto",
    },

    -- 邮件设置
    mail = {
        default_priority = "normal", -- low/normal/high
        auto_save_draft = true,
        draft_interval = 60,         -- seconds
        request_read_receipt = false,
        request_delivery_receipt = false,
        forward_as_attachment = false,
        reply_prefix = "Re: ",
        reply_all_default = false,
    },

    -- 发送设置
    sending = {
        default_signature = "",
        signature_position = "below",  -- above/below
        add_vcard = false,
        add_my_address = false,
        default_cc = "",
        default_bcc = "",
    },

    -- 同步设置
    sync = {
        auto_sync = true,
        sync_interval = 300,         -- seconds
        sync_folders = {
            "INBOX", "Sent", "Drafts", "Trash",
        },
        sync_on_startup = true,
        sync_on_wake = true,
        background_sync = true,
        idle_enabled = true,
        idle_interval = 1800,        -- seconds (30 min)
        max_sync_messages = 100,
    },

    -- 通知设置
    notifications = {
        enabled = true,
        new_mail = true,
        new_mail_sound = true,
        unread_count = true,
        desktop_notification = true,
        notification_duration = 5,    -- seconds
        filter_senders = {
            enabled = false,
            list = {},
        },
    },

    -- 安全设置
    security = {
        encrypt_emails = false,
        sign_emails = false,
        max_attachment_size = 25 * 1024 * 1024,  -- 25 MB
        allow_external_images = false,
        block_trackers = true,
        strip_html = false,
    },

    -- 存储设置
    storage = {
        keep_local_copy = true,
        local_cache_size = 500 * 1024 * 1024,  -- 500 MB
        auto_cleanup = true,
        cleanup_interval = 7,     -- days
        delete_permanently = false,
        compress_attachments = false,
    },

    -- 联系人设置
    contacts = {
        auto_save_recipients = true,
        suggest_contacts = true,
        show_only_in_account = true,
    },

    -- 过滤规则
    filters = {
        enabled = true,
        apply_on_send = false,
        rules = {},
    },

    -- 快捷键
    shortcuts = {
        compose = "c",
        reply = "r",
        reply_all = "a",
        forward = "f",
        delete = "d",
        archive = "e",
        search = "/",
        next_message = "j",
        previous_message = "k",
    },
}

-- ============================================
-- 配置管理器
-- ============================================

local ProfileManager = {}
ProfileManager.__index = ProfileManager

--- 创建配置管理器
function _M.create_manager(account_id)
    local self = setmetatable({}, ProfileManager)

    self.account_id = account_id
    self._settings = nil
    self._dirty = false

    return self
end

--- 加载配置
function ProfileManager:load()
    -- 从存储加载
    local storage = require("storage.xiyuan_storage")
    local cached = storage.cache_get("profile:" .. self.account_id)

    if cached then
        self._settings = self:_merge_with_defaults(cached)
    else
        self._settings = self:_deep_copy(_M.DEFAULT_SETTINGS)
    end

    return self._settings
end

--- 保存配置
function ProfileManager:save()
    if not self._settings then
        return false
    end

    local storage = require("storage.xiyuan_storage")
    storage.cache_set("profile:" .. self.account_id, self._settings)

    self._dirty = false
    return true
end

--- 获取设置
function ProfileManager:get(key)
    if not self._settings then
        self:load()
    end

    if not key then
        return self._settings
    end

    local keys = self:_split_key(key)
    local value = self._settings

    for _, k in ipairs(keys) do
        if type(value) ~= "table" then
            return nil
        end
        value = value[k]
    end

    return value
end

--- 设置值
function ProfileManager:set(key, value)
    if not self._settings then
        self:load()
    end

    local keys = self:_split_key(key)
    local target = self._settings

    for i = 1, #keys - 1 do
        local k = keys[i]
        if type(target[k]) ~= "table" then
            target[k] = {}
        end
        target = target[k]
    end

    target[keys[#keys]] = value
    self._dirty = true

    return true
end

--- 重置为默认值
function ProfileManager:reset(category)
    if category then
        self._settings[category] = self:_deep_copy(_M.DEFAULT_SETTINGS[category])
    else
        self._settings = self:_deep_copy(_M.DEFAULT_SETTINGS)
    end

    self._dirty = true
    return true
end

--- 导出配置
function ProfileManager:export()
    if not self._settings then
        self:load()
    end

    return self:_deep_copy(self._settings)
end

--- 导入配置
function ProfileManager:import(settings)
    if not settings then
        return false, "No settings provided"
    end

    self._settings = self:_merge_with_defaults(settings)
    self._dirty = true

    return self:save()
end

-- ============================================
-- 辅助方法
-- ============================================

function ProfileManager:_split_key(key)
    local keys = {}
    for k in key:gmatch("[^.]+") do
        table.insert(keys, k)
    end
    return keys
end

function ProfileManager:_deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = self:_deep_copy(v)
    end
    return copy
end

function ProfileManager:_merge_with_defaults(settings)
    local result = self:_deep_copy(_M.DEFAULT_SETTINGS)

    for category, values in pairs(settings or {}) do
        if type(values) == "table" then
            if not result[category] then
                result[category] = {}
            end
            for key, value in pairs(values) do
                result[category][key] = value
            end
        else
            result[category] = values
        end
    end

    return result
end

-- ============================================
-- 预设配置
-- ============================================

_M.PRESETS = {
    -- 简洁模式
    minimal = {
        ui = {
            compact_view = true,
            show_icons = false,
            preview_pane = "none",
        },
    },

    -- 高对比度
    high_contrast = {
        ui = {
            theme = "dark",
            font_size = 16,
        },
    },

    -- 移动模式
    mobile = {
        ui = {
            compact_view = true,
            preview_pane = "none",
        },
        notifications = {
            desktop_notification = true,
        },
    },

    -- 离线模式
    offline = {
        sync = {
            auto_sync = false,
            background_sync = false,
        },
        storage = {
            keep_local_copy = true,
            local_cache_size = 1024 * 1024 * 1024,  -- 1 GB
        },
    },

    -- 隐私模式
    privacy = {
        security = {
            allow_external_images = false,
            block_trackers = true,
        },
        notifications = {
            enabled = false,
        },
    },
}

--- 应用预设
function ProfileManager:apply_preset(preset_name)
    local preset = _M.PRESETS[preset_name]
    if not preset then
        return false, "Unknown preset: " .. preset_name
    end

    for category, values in pairs(preset) do
        if type(values) == "table" then
            if not self._settings[category] then
                self._settings[category] = {}
            end
            for key, value in pairs(values) do
                self._settings[category][key] = value
            end
        end
    end

    self._dirty = true
    return true
end

-- ============================================
-- 配置验证
-- ============================================

--- 验证配置值
function _M.validate(settings)
    local errors = {}

    -- UI 验证
    if settings.ui then
        if settings.ui.theme and not _M.valid_themes[settings.ui.theme] then
            table.insert(errors, "Invalid theme: " .. settings.ui.theme)
        end
        if settings.ui.font_size and (settings.ui.font_size < 8 or settings.ui.font_size > 72) then
            table.insert(errors, "Font size must be between 8 and 72")
        end
    end

    -- 同步验证
    if settings.sync then
        if settings.sync.sync_interval and settings.sync.sync_interval < 60 then
            table.insert(errors, "Sync interval must be at least 60 seconds")
        end
        if settings.sync.idle_interval and settings.sync.idle_interval < 60 then
            table.insert(errors, "Idle interval must be at least 60 seconds")
        end
    end

    -- 安全验证
    if settings.security then
        if settings.security.max_attachment_size and settings.security.max_attachment_size > 100 * 1024 * 1024 then
            table.insert(errors, "Max attachment size cannot exceed 100 MB")
        end
    end

    return #errors == 0 and true or errors
end

_M.valid_themes = {
    auto = true,
    light = true,
    dark = true,
}

-- ============================================
-- 快捷方法
-- ============================================

local _manager_cache = {}

--- 获取账户配置
function _M.get_profile(account_id)
    if not _manager_cache[account_id] then
        _manager_cache[account_id] = _M.create_manager(account_id)
        _manager_cache[account_id]:load()
    end
    return _manager_cache[account_id]
end

--- 清除缓存
function _M.clear_cache(account_id)
    if account_id then
        _manager_cache[account_id] = nil
    else
        _manager_cache = {}
    end
end

return _M
