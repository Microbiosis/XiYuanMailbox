--[[
    Multi-language Support Module (i18n)
    多语言支持模块 (i18n)
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides multi-language support, session language preference, dynamic translation loading
    提供多语言、会话语言偏好、动态翻译加载功能
]]
local _M = {}
-- Safe loadfile with whitelist / 带白名单的安全文件加载
-- @author Microbiosis (明微)
local safe_loadfile = require("xiyuan.lib.utils.common").safe_loadfile
-- ============================================================================
-- 模块级别变量
-- ============================================================================
-- 语言包缓存
local translations_cache = {}
-- 默认语言
local DEFAULT_LOCALE = "zh_CN"
-- 当前语言
local current_locale = DEFAULT_LOCALE
-- 语言包目录
local locales_path = "locales"
-- 支持的语言列表
local supported_locales = {
    "zh_CN",  -- 简体中文
    "en_US",  -- 英语
}
-- 路径分隔符
local SEP = package.config:sub(1, 1)
-- ============================================================================
-- 内置翻译数据
-- ============================================================================
local built_in_translations = {}
built_in_translations["zh_CN"] = {
    -- 通用
    ["app.name"] = "汐源邮箱",
    ["app.version"] = "版本",

    -- 邮件
    ["mail.inbox"] = "收件箱",
    ["mail.sent"] = "已发送",
    ["mail.drafts"] = "草稿箱",
    ["mail.trash"] = "垃圾箱",
    ["mail.subject"] = "主题",
    ["mail.from"] = "发件人",
    ["mail.to"] = "收件人",
    ["mail.date"] = "日期",
    ["mail.body"] = "正文",
    ["mail.attachment"] = "附件",
    ["mail.unread"] = "未读",
    ["mail.read"] = "已读",
    ["mail.flagged"] = "已标记",
    ["mail.deleted"] = "已删除",

    -- 操作
    ["action.send"] = "发送",
    ["action.reply"] = "回复",
    ["action.forward"] = "转发",
    ["action.delete"] = "删除",
    ["action.compose"] = "写邮件",
    ["action.save"] = "保存",
    ["action.cancel"] = "取消",
    ["action.search"] = "搜索",
    ["action.refresh"] = "刷新",

    -- 状态
    ["status.connecting"] = "连接中...",
    ["status.connected"] = "已连接",
    ["status.disconnected"] = "已断开",
    ["status.error"] = "错误",
    ["status.success"] = "成功",
    ["status.failed"] = "失败",

    -- 错误
    ["error.network"] = "网络错误",
    ["error.auth"] = "认证失败",
    ["error.timeout"] = "连接超时",
    ["error.not_found"] = "未找到",
    ["error.invalid"] = "无效输入",

    -- 确认
    ["confirm.delete"] = "确定要删除吗？",
    ["confirm.send"] = "确定要发送吗？",
    ["confirm.discard"] = "确定要放弃吗？",
}
built_in_translations["en_US"] = {
    -- General
    ["app.name"] = "XiYuan Mail",
    ["app.version"] = "Version",

    -- Mail
    ["mail.inbox"] = "Inbox",
    ["mail.sent"] = "Sent",
    ["mail.drafts"] = "Drafts",
    ["mail.trash"] = "Trash",
    ["mail.subject"] = "Subject",
    ["mail.from"] = "From",
    ["mail.to"] = "To",
    ["mail.date"] = "Date",
    ["mail.body"] = "Body",
    ["mail.attachment"] = "Attachment",
    ["mail.unread"] = "Unread",
    ["mail.read"] = "Read",
    ["mail.flagged"] = "Flagged",
    ["mail.deleted"] = "Deleted",

    -- Actions
    ["action.send"] = "Send",
    ["action.reply"] = "Reply",
    ["action.forward"] = "Forward",
    ["action.delete"] = "Delete",
    ["action.compose"] = "Compose",
    ["action.save"] = "Save",
    ["action.cancel"] = "Cancel",
    ["action.search"] = "Search",
    ["action.refresh"] = "Refresh",

    -- Status
    ["status.connecting"] = "Connecting...",
    ["status.connected"] = "Connected",
    ["status.disconnected"] = "Disconnected",
    ["status.error"] = "Error",
    ["status.success"] = "Success",
    ["status.failed"] = "Failed",

    -- Errors
    ["error.network"] = "Network error",
    ["error.auth"] = "Authentication failed",
    ["error.timeout"] = "Connection timeout",
    ["error.not_found"] = "Not found",
    ["error.invalid"] = "Invalid input",

    -- Confirm
    ["confirm.delete"] = "Are you sure you want to delete?",
    ["confirm.send"] = "Are you sure you want to send?",
    ["confirm.discard"] = "Are you sure you want to discard?",
}
-- ============================================================================
-- 工具函数
-- ============================================================================
--- 获取路径分隔符对应的 Lua 模式字符
local function get_sep_pattern()
    if SEP == "\\" then
        return "[/\\]"
    else
        return "[/]"
    end
end
--- 获取模块所在的基准目录
local function get_base_dir()
    local depth = 1
    local max_depth = 15
    while depth <= max_depth do
        local info = debug.getinfo(depth, "S")
        if not info then break end
        if info.source and info.source:sub(1, 1) == "@" then
            local source_path = info.source:sub(2)
            local sep_pattern = get_sep_pattern()
            local dir = source_path:gsub(sep_pattern .. "[^" .. sep_pattern .. "]*$", "")
            -- 检查是否是 lib 目录
            if dir:match(sep_pattern .. "lib$") then
                return dir:gsub(sep_pattern .. "lib$", "")
            end
        end
        depth = depth + 1
    end
    return ""
end
--- Ensure path ends with separator
--- 确保路径以分隔符结尾
--- @param path string Path to check / 要检查的路径
--- @return string Path with trailing separator / 带尾部分隔符的路径
local function ensure_trailing_sep(path)
    if path and path ~= "" and not path:match(SEP .. "$") then
        return path .. SEP
    end
    return path
end
--- Test if a directory path is valid by checking for locale file
--- 通过检查语言文件来测试目录路径是否有效
--- @param dir string Directory path / 目录路径
--- @return boolean Whether directory is valid / 目录是否有效
local function test_locales_dir(dir)
    local test_file = io.open(dir .. SEP .. "zh_CN.lua", "r")
    if test_file then
        test_file:close()
        return true
    end
    return false
end
--- Get the full locales directory path
--- 获取完整的 locales 目录路径
--- @return string Full locales directory path / 完整的locales目录路径
local function get_locales_dir()
    -- Try candidate paths first / 优先尝试候选路径
    local candidates = {
        locales_path,
        "./locales",
        "./locales",
    }
    for _, dir in ipairs(candidates) do
        if test_locales_dir(dir) then
            return dir
        end
    end
    -- Try base directory / 尝试基准目录
    local base = get_base_dir()
    if base and base ~= "" then
        base = ensure_trailing_sep(base)
        local full_path = base .. locales_path
        if test_locales_dir(full_path) then
            return full_path
        end
    end
    return locales_path
end
--- 安全加载 Lua 文件 (使用白名单验证)
--- Uses whitelist-protected safe_loadfile from common module
--- 使用common模块的白名单保护safe_loadfile
--- @author Microbiosis (明微)
local function load_translation_file(filepath)
    -- Use safe_loadfile with whitelist validation / 使用带白名单验证的安全文件加载
    local chunk, err = safe_loadfile(filepath)
    if not chunk then
        return nil, err
    end
    -- Execute with pcall protection / 使用pcall保护执行
    local ok, result = pcall(chunk)
    if not ok then
        return nil, "Failed to execute: " .. tostring(result)
    end

    -- Validate return type / 验证返回类型
    if type(result) ~= "table" then
        return nil, "Invalid translation file: expected table"
    end
    return result, nil
end
--- 字符串插值
local function interpolate(template, vars)
    if not template then
        return ""
    end
    if type(template) ~= "string" then
        return tostring(template)
    end
    if not vars or next(vars) == nil then
        return template
    end
    -- 使用 {key} 格式插值
    local result = template:gsub("{(%w+)}", function(key)
        local value = vars[key]
        if value ~= nil then
            return tostring(value)
        end
        return "{" .. key .. "}"
    end)
    return result
end
--- 深度合并表
local function deep_merge(base, override)
    local result = {}
    for k, v in pairs(base or {}) do
        result[k] = v
    end
    for k, v in pairs(override or {}) do
        if type(v) == "table" and type(result[k]) == "table" then
            result[k] = deep_merge(result[k], v)
        else
            result[k] = v
        end
    end
    return result
end
-- ============================================================================
-- 公共 API
-- ============================================================================
--- 设置语言包目录
function _M.set_locales_path(path)
    if path and type(path) == "string" and path ~= "" then
        locales_path = path
    end
end
--- 获取当前 locales 目录
function _M.get_locales_path()
    return locales_path
end
--- 获取当前语言
function _M.get_locale()
    return current_locale
end
--- 设置当前语言
function _M.set_locale(locale)
    if not locale or type(locale) ~= "string" then
        return false
    end

    -- 检查语言是否支持
    local supported = false
    for _, loc in ipairs(supported_locales) do
        if loc == locale then
            supported = true
            break
        end
    end

    if not supported then
        -- 尝试加载
        local success = _M.load_locale(locale)
        if not success then
            return false
        end
    end

    current_locale = locale
    return true
end
--- 获取支持的语言列表
function _M.get_supported_locales()
    local result = {}
    for _, loc in ipairs(supported_locales) do
        table.insert(result, loc)
    end
    return result
end
--- 添加支持的语言
function _M.add_locale(locale)
    if not locale or type(locale) ~= "string" then
        return false
    end

    for _, loc in ipairs(supported_locales) do
        if loc == locale then
            return true  -- 已存在
        end
    end

    table.insert(supported_locales, locale)
    return true
end
--- 加载语言包
function _M.load_locale(locale)
    if not locale or type(locale) ~= "string" then
        return false
    end

    -- 检查缓存
    if translations_cache[locale] then
        return true
    end

    -- 检查内置翻译
    if built_in_translations[locale] then
        translations_cache[locale] = built_in_translations[locale]
        return true
    end

    -- 尝试从文件加载
    local locales_dir = get_locales_dir()
    local filepath = locales_dir .. SEP .. locale .. ".lua"

    local translations = load_translation_file(filepath)
    if translations then
        translations_cache[locale] = translations
        -- 添加到支持列表
        _M.add_locale(locale)
        return true
    end

    return false
end
--- 卸载语言包
function _M.unload_locale(locale)
    if translations_cache[locale] then
        translations_cache[locale] = nil
        return true
    end
    return false
end
--- 获取翻译
function _M.get(key, vars)
    if not key or type(key) ~= "string" then
        return key or ""
    end

    -- 确保当前语言已加载
    if not translations_cache[current_locale] then
        _M.load_locale(current_locale)
    end

    -- 获取翻译
    local translations = translations_cache[current_locale]
    local value = nil

    if translations then
        value = translations[key]
    end

    -- 如果没有翻译，尝试默认语言
    if value == nil and current_locale ~= DEFAULT_LOCALE then
        if not translations_cache[DEFAULT_LOCALE] then
            _M.load_locale(DEFAULT_LOCALE)
        end
        translations = translations_cache[DEFAULT_LOCALE]
        if translations then
            value = translations[key]
        end
    end

    -- 如果还是没有，返回键名
    if value == nil then
        return key
    end

    -- 插值
    if vars then
        return interpolate(value, vars)
    end

    return value
end
--- 批量获取翻译
function _M.get_batch(keys)
    local result = {}
    for _, key in ipairs(keys) do
        result[key] = _M.get(key)
    end
    return result
end
--- 设置翻译
function _M.set(key, value, locale)
    locale = locale or current_locale

    if not translations_cache[locale] then
        translations_cache[locale] = {}
    end

    translations_cache[locale][key] = value
    return true
end
--- 合并翻译
function _M.merge(translations, locale)
    locale = locale or current_locale

    if not translations_cache[locale] then
        translations_cache[locale] = {}
    end

    translations_cache[locale] = deep_merge(translations_cache[locale], translations)
    return true
end
--- 清除翻译缓存
function _M.clear_cache()
    -- 保留内置翻译
    for locale, _ in pairs(translations_cache) do
        if not built_in_translations[locale] then
            translations_cache[locale] = nil
        end
    end
end
--- 清除所有翻译缓存
function _M.clear_all_cache()
    translations_cache = {}
end
--- 获取所有翻译键
function _M.get_keys(locale)
    locale = locale or current_locale

    if not translations_cache[locale] then
        _M.load_locale(locale)
    end

    local translations = translations_cache[locale]
    if not translations then
        return {}
    end

    local keys = {}
    for key, _ in pairs(translations) do
        table.insert(keys, key)
    end

    return keys
end
--- 翻译格式化（快捷方法）
function _M.t(key, vars)
    return _M.get(key, vars)
end
--- 格式化翻译（支持复数和格式化）
function _M.format(key, count, vars)
    vars = vars or {}
    vars.count = count

    local translation = _M.get(key, vars)

    -- 简单的复数支持
    if type(count) == "number" then
        local plural_key = key .. ".plural"
        local plural = _M.get(plural_key)
        if plural ~= plural_key then
            -- 根据数量选择
            if count == 1 then
                return translation
            else
                return plural
            end
        end
    end

    return translation
end
-- ============================================================================
-- 语言别名映射
-- ============================================================================
local locale_aliases = {
    ["zh"] = "zh_CN",
    ["zh-hans"] = "zh_CN",
    ["zh-cn"] = "zh_CN",
    ["en"] = "en_US",
    ["en-gb"] = "en_US",
    ["en-us"] = "en_US",
}
--- 解析 Accept-Language 头
function _M.parse_accept_language(header)
    if not header or type(header) ~= "string" then
        return { current_locale }
    end

    local locales = {}

    for part in header:gmatch("[^,]+") do
        local locale = part:gsub("%s+", ""):gsub(";.*$", "")
        locale = locale_aliases[locale:lower()] or locale
        table.insert(locales, locale)
    end

    return locales
end
--- 自动检测最佳语言
function _M.detect_locale(accept_language)
    -- 首先尝试用户指定的语言
    if accept_language then
        local locales = _M.parse_accept_language(accept_language)
        for _, locale in ipairs(locales) do
            if _M.load_locale(locale) then
                return locale
            end
        end
    end

    -- 尝试系统语言
    local system_locale = os.getenv("LANG") or ""
    if system_locale ~= "" then
        local locale = system_locale:gsub("[._].*$", ""):gsub("-", "_")
        locale = locale_aliases[locale:lower()] or locale
        if _M.load_locale(locale) then
            return locale
        end
    end

    -- 返回默认语言
    return DEFAULT_LOCALE
end
-- ============================================================================
-- 初始化
-- ============================================================================
-- 预加载默认语言
_M.load_locale(DEFAULT_LOCALE)
-- 如果英文也内置了，一并加载
if built_in_translations["en_US"] then
    translations_cache["en_US"] = built_in_translations["en_US"]
    _M.add_locale("en_US")
end
return _M
