--[[
    XiYuanI18n.lua - 国际化模块（薄封装层）
    -- @module XiYuanI18n

    V3.5.2: 主体逻辑迁移到 Flutter (AppLocalizations + intl)。
    保留常量表和 OOP API 供 Lua 侧兼容调用。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local string = string
local tostring = tostring
local math = math
local os = os

local XiYuanI18n = {}
XiYuanI18n.__index = XiYuanI18n
XiYuanI18n.__name = "XiYuanI18n"

------------------------------------------------------------------------------
-- 内置语言常量
------------------------------------------------------------------------------

XiYuanI18n.LANG = {
    AUTO   = "auto",
    ZH_CN  = "zh_CN",
    ZH_TW  = "zh_TW",
    EN_US  = "en_US",
    EN_GB  = "en_GB",
    JA_JP  = "ja_JP",
    KO_KR  = "ko_KR",
    ES_ES  = "es_ES",
    FR_FR  = "fr_FR",
    DE_DE  = "de_DE",
    RU_RU  = "ru_RU",
    PT_BR  = "pt_BR",
}

XiYuanI18n.LANG_NAMES = {
    [XiYuanI18n.LANG.ZH_CN] = "简体中文",
    [XiYuanI18n.LANG.ZH_TW] = "繁體中文",
    [XiYuanI18n.LANG.EN_US] = "English (US)",
    [XiYuanI18n.LANG.EN_GB] = "English (UK)",
    [XiYuanI18n.LANG.JA_JP] = "日本語",
    [XiYuanI18n.LANG.KO_KR] = "한국어",
    [XiYuanI18n.LANG.ES_ES] = "Español",
    [XiYuanI18n.LANG.FR_FR] = "Français",
    [XiYuanI18n.LANG.DE_DE] = "Deutsch",
    [XiYuanI18n.LANG.RU_RU] = "Русский",
    [XiYuanI18n.LANG.PT_BR] = "Português (Brasil)",
}

XiYuanI18n.LANG_FAMILIES = {
    zh = { XiYuanI18n.LANG.ZH_CN, XiYuanI18n.LANG.ZH_TW },
    en = { XiYuanI18n.LANG.EN_US, XiYuanI18n.LANG.EN_GB },
    ja = { XiYuanI18n.LANG.JA_JP },
    ko = { XiYuanI18n.LANG.KO_KR },
    es = { XiYuanI18n.LANG.ES_ES },
    fr = { XiYuanI18n.LANG.FR_FR },
    de = { XiYuanI18n.LANG.DE_DE },
    ru = { XiYuanI18n.LANG.RU_RU },
    pt = { XiYuanI18n.LANG.PT_BR },
}

------------------------------------------------------------------------------
-- 内置翻译表 (zh_CN, en_US, ja_JP)
-- 其余语言由 Flutter AppLocalizations 承载，Lua 侧仅保留回退
------------------------------------------------------------------------------

local BUILTIN = {}

BUILTIN.zh_CN = {
    app_name = "汐源邮箱",
    app_description = "潮汐之源，连接无限",
    ["button.ok"] = "确定", ["button.cancel"] = "取消",
    ["button.save"] = "保存", ["button.delete"] = "删除",
    ["button.edit"] = "编辑", ["button.send"] = "发送",
    ["button.reply"] = "回复", ["button.forward"] = "转发",
    ["button.compose"] = "撰写",
    ["folder.inbox"] = "收件箱", ["folder.sent"] = "已发送",
    ["folder.drafts"] = "草稿箱", ["folder.trash"] = "垃圾箱",
    ["folder.spam"] = "垃圾邮件", ["folder.archive"] = "归档",
    ["status.sending"] = "发送中...", ["status.sent"] = "已发送",
    ["status.failed"] = "发送失败", ["status.loading"] = "加载中...",
    ["status.saved"] = "已保存", ["status.composing"] = "撰写中",
    ["error.network"] = "网络错误", ["error.timeout"] = "连接超时",
    ["error.auth"] = "认证失败", ["error.server"] = "服务器错误",
    ["error.unknown"] = "未知错误",
    ["time.just_now"] = "刚刚",
    ["time.minutes_ago.0"] = "{n} 分钟前", ["time.minutes_ago.1"] = "{n} 分钟前",
    ["time.hours_ago.0"] = "{n} 小时前", ["time.hours_ago.1"] = "{n} 小时前",
    ["time.days_ago.0"] = "{n} 天前", ["time.days_ago.1"] = "{n} 天前",
    ["time.months_ago.0"] = "{n} 个月前", ["time.months_ago.1"] = "{n} 个月前",
    ["time.years_ago.0"] = "{n} 年前", ["time.years_ago.1"] = "{n} 年前",
    ["mail.count.0"] = "{n} 封邮件", ["mail.count.1"] = "{n} 封邮件",
    ["unread.count.0"] = "{n} 封未读", ["unread.count.1"] = "{n} 封未读",
}

BUILTIN.en_US = {
    app_name = "XiYuan Mailbox",
    app_description = "Tidal Origins, Connecting Infinity",
    ["button.ok"] = "OK", ["button.cancel"] = "Cancel",
    ["button.save"] = "Save", ["button.delete"] = "Delete",
    ["button.edit"] = "Edit", ["button.send"] = "Send",
    ["button.reply"] = "Reply", ["button.forward"] = "Forward",
    ["button.compose"] = "Compose",
    ["folder.inbox"] = "Inbox", ["folder.sent"] = "Sent",
    ["folder.drafts"] = "Drafts", ["folder.trash"] = "Trash",
    ["folder.spam"] = "Spam", ["folder.archive"] = "Archive",
    ["status.sending"] = "Sending...", ["status.sent"] = "Sent",
    ["status.failed"] = "Failed", ["status.loading"] = "Loading...",
    ["status.saved"] = "Saved", ["status.composing"] = "Composing",
    ["error.network"] = "Network error", ["error.timeout"] = "Connection timeout",
    ["error.auth"] = "Authentication failed", ["error.server"] = "Server error",
    ["error.unknown"] = "Unknown error",
    ["time.just_now"] = "Just now",
    ["time.minutes_ago.0"] = "{n} minute ago", ["time.minutes_ago.1"] = "{n} minutes ago",
    ["time.hours_ago.0"] = "{n} hour ago", ["time.hours_ago.1"] = "{n} hours ago",
    ["time.days_ago.0"] = "{n} day ago", ["time.days_ago.1"] = "{n} days ago",
    ["time.months_ago.0"] = "{n} month ago", ["time.months_ago.1"] = "{n} months ago",
    ["time.years_ago.0"] = "{n} year ago", ["time.years_ago.1"] = "{n} years ago",
    ["mail.count.0"] = "{n} mail", ["mail.count.1"] = "{n} mails",
    ["unread.count.0"] = "{n} unread", ["unread.count.1"] = "{n} unread",
}

BUILTIN.ja_JP = {
    app_name = "汐源メール",
    app_description = "潮汐の源、無限を繋ぐ",
    ["button.ok"] = "OK", ["button.cancel"] = "キャンセル",
    ["button.save"] = "保存", ["button.delete"] = "削除",
    ["button.edit"] = "編集", ["button.send"] = "送信",
    ["button.reply"] = "返信", ["button.forward"] = "転送",
    ["button.compose"] = "作成",
    ["folder.inbox"] = "受信箱", ["folder.sent"] = "送信済み",
    ["folder.drafts"] = "下書き", ["folder.trash"] = "ゴミ箱",
    ["folder.spam"] = "迷惑メール", ["folder.archive"] = "アーカイブ",
    ["status.sending"] = "送信中...", ["status.sent"] = "送信完了",
    ["status.failed"] = "送信失敗", ["status.loading"] = "読み込み中...",
    ["status.saved"] = "保存済み", ["status.composing"] = "作成中",
    ["error.network"] = "ネットワークエラー", ["error.timeout"] = "接続タイムアウト",
    ["error.auth"] = "認証失敗", ["error.server"] = "サーバーエラー",
    ["error.unknown"] = "不明なエラー",
    ["time.just_now"] = "たった今",
    ["time.minutes_ago.0"] = "{n} 分前", ["time.minutes_ago.1"] = "{n} 分前",
    ["time.hours_ago.0"] = "{n} 時間前", ["time.hours_ago.1"] = "{n} 時間前",
    ["time.days_ago.0"] = "{n} 日前", ["time.days_ago.1"] = "{n} 日前",
    ["time.months_ago.0"] = "{n} ヶ月前", ["time.months_ago.1"] = "{n} ヶ月前",
    ["time.years_ago.0"] = "{n} 年前", ["time.years_ago.1"] = "{n} 年前",
    ["mail.count.0"] = "{n} 件のメール", ["mail.count.1"] = "{n} 件のメール",
    ["unread.count.0"] = "{n} 件の未読", ["unread.count.1"] = "{n} 件の未読",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

function XiYuanI18n.new(options)
    local self = setmetatable({}, XiYuanI18n)
    options = options or {}

    self._options = {
        default_lang  = options.default_lang  or XiYuanI18n.LANG.ZH_CN,
        fallback_lang = options.fallback_lang or XiYuanI18n.LANG.EN_US,
        auto_detect   = options.auto_detect ~= false,
    }
    self._current_lang  = self._options.default_lang
    self._translations  = {}
    self._loaded_locales = {}

    -- 加载内置翻译
    for lang, tbl in pairs(BUILTIN) do
        self._translations[lang] = tbl
        self._loaded_locales[lang] = true
    end

    -- 自动检测语言
    if self._options.auto_detect then
        self:detect_language()
    end

    return self
end

------------------------------------------------------------------------------
-- 语言检测
------------------------------------------------------------------------------

function XiYuanI18n:detect_language()
    -- 环境变量
    local lang = os.getenv("LANG") or os.getenv("LC_ALL") or os.getenv("LANGUAGE")
    if lang then
        local detected = self:_parse_locale(lang)
        if detected then self._current_lang = detected; return detected end
    end

    -- Rust ext.platform
    if _G.ext and _G.ext.platform and _G.ext.platform.system and _G.ext.platform.system.locale then
        local loc = _G.ext.platform.system.locale()
        if loc then
            local detected = self:_parse_locale(loc)
            if detected then self._current_lang = detected; return detected end
        end
    end

    self._current_lang = self._options.default_lang
    return self._current_lang
end

function XiYuanI18n:_parse_locale(locale)
    locale = locale:gsub("[.@].*", ""):gsub("-", "_")
    local upper = locale:upper()
    if XiYuanI18n.LANG[upper] then return XiYuanI18n.LANG[upper] end

    local lang, _ = locale:match("^(%a%a)_(%a%a)")
    if lang then
        local family = XiYuanI18n.LANG_FAMILIES[lang:lower()]
        if family and #family > 0 then return family[1] end
    end

    local lang_only = locale:match("^(%a%a)")
    if lang_only then
        local family = XiYuanI18n.LANG_FAMILIES[lang_only:lower()]
        if family and #family > 0 then return family[1] end
    end
    return nil
end

------------------------------------------------------------------------------
-- 语言管理
------------------------------------------------------------------------------

function XiYuanI18n:set_language(lang)
    if lang == XiYuanI18n.LANG.AUTO then return self:detect_language() end
    if not XiYuanI18n.LANG[lang:upper():gsub("-", "_")] then
        return false, "Unsupported language: " .. lang
    end
    self._current_lang = lang:lower()
    self:ensure_loaded(self._current_lang)
    return true, nil
end

function XiYuanI18n:get_language()    return self._current_lang end
function XiYuanI18n:get_language_name()
    return XiYuanI18n.LANG_NAMES[self._current_lang]
        or XiYuanI18n.LANG_NAMES[self._current_lang:upper()]
        or self._current_lang
end

function XiYuanI18n:list_languages()
    local langs = {}
    for code, name in pairs(XiYuanI18n.LANG_NAMES) do
        langs[#langs + 1] = { code = code, name = name }
    end
    return langs
end

function XiYuanI18n:is_language_supported(lang)
    return XiYuanI18n.LANG[lang:upper():gsub("-", "_")] ~= nil
end

------------------------------------------------------------------------------
-- 翻译加载
------------------------------------------------------------------------------

function XiYuanI18n:ensure_loaded(lang)
    lang = lang or self._current_lang
    if not self._loaded_locales[lang] then
        self._loaded_locales[lang] = true
    end
end

function XiYuanI18n:load_locale(lang, _path)
    lang = lang or self._current_lang
    if BUILTIN[lang] then
        self._translations[lang] = BUILTIN[lang]
        self._loaded_locales[lang] = true
        return true
    end
    return false
end

function XiYuanI18n:add_translations(lang, translations)
    if not self._translations[lang] then self._translations[lang] = {} end
    for k, v in pairs(translations) do self._translations[lang][k] = v end
    self._loaded_locales[lang] = true
end

function XiYuanI18n:merge_translations(lang, translations)
    self:add_translations(lang, translations)
end

------------------------------------------------------------------------------
-- 翻译查询
------------------------------------------------------------------------------

function XiYuanI18n:_normalize_lang(lang)
    if not lang then return nil end
    local base, rest = lang:match("^(%a+)_?(.*)$")
    if rest and #rest > 0 then return base .. "_" .. rest:upper() end
    return lang:lower()
end

function XiYuanI18n:_replace_params(text, params)
    for key, value in pairs(params) do
        text = text:gsub("{" .. key .. "}", tostring(value))
    end
    return text
end

function XiYuanI18n:translate(key, params, lang)
    lang = self:_normalize_lang(lang or self._current_lang)
    self:ensure_loaded(lang)

    local translation = self._translations[lang] and self._translations[lang][key]

    if not translation and lang ~= self._options.fallback_lang then
        local fb = self:_normalize_lang(self._options.fallback_lang)
        translation = self._translations[fb] and self._translations[fb][key]
    end

    if not translation then translation = key end
    if params then translation = self:_replace_params(translation, params) end
    return translation
end

function XiYuanI18n.t(key, params, lang)
    return self:translate(key, params, lang)
end

function XiYuanI18n:translate_plural(key, n, params, lang)
    lang = self:_normalize_lang(lang or self._current_lang)
    self:ensure_loaded(lang)

    local plural_key = key .. "." .. (n == 1 and "0" or "1")
    local translation = self._translations[lang] and self._translations[lang][plural_key]
    if not translation then
        translation = self._translations[lang] and self._translations[lang][key]
    end
    if not translation then
        local fb = self:_normalize_lang(self._options.fallback_lang)
        translation = self._translations[fb] and self._translations[fb][plural_key]
    end
    if not translation then
        local fb = self:_normalize_lang(self._options.fallback_lang)
        translation = self._translations[fb] and self._translations[fb][key]
    end
    if not translation then translation = key end

    params = params or {}
    params.n = n
    return self:_replace_params(translation, params)
end

function XiYuanI18n.tn(key, n, params, lang)
    return self:translate_plural(key, n, params, lang)
end

------------------------------------------------------------------------------
-- 格式化 (保留 Lua 侧兼容，主要逻辑已迁至 Flutter)
------------------------------------------------------------------------------

function XiYuanI18n:format_number(num, options, _lang)
    options = options or {}
    local decimals = options.decimals or 2
    local formatted = string.format("%." .. decimals .. "f", num)
    local integer, fraction = formatted:match("^(%-?%d+)(%.%d+)")
    if not integer then return formatted end

    local sign = ""
    if integer:sub(1, 1) == "-" then sign = "-"; integer = integer:sub(2) end
    local ts = options.thousands_sep or ","
    local result = ""
    while #integer > 3 do
        result = ts .. integer:sub(-3) .. result
        integer = integer:sub(1, -4)
    end
    return sign .. integer .. result .. (fraction or "")
end

function XiYuanI18n:format_currency(amount, currency, options, lang)
    local symbols = { CNY = "¥", USD = "$", EUR = "€", GBP = "£",
                      JPY = "¥", KRW = "₩", RUB = "₽" }
    options = options or {}
    local symbol = symbols[currency] or currency
    local formatted = self:format_number(amount, { decimals = 2 }, lang)
    if (options.position or "before") == "before" then
        return symbol .. formatted
    else
        return formatted .. " " .. symbol
    end
end

function XiYuanI18n:format_relative(ts, _options, _lang)
    local now = os.time()
    local diff = now - ts
    if diff < 60    then return self:translate("time.just_now", nil, _lang) end
    if diff < 3600  then return self:translate_plural("time.minutes_ago", math.floor(diff / 60), nil, _lang) end
    if diff < 86400 then return self:translate_plural("time.hours_ago", math.floor(diff / 3600), nil, _lang) end
    if diff < 2592000 then return self:translate_plural("time.days_ago", math.floor(diff / 86400), nil, _lang) end
    if diff < 31536000 then return self:translate_plural("time.months_ago", math.floor(diff / 2592000), nil, _lang) end
    return self:translate_plural("time.years_ago", math.floor(diff / 31536000), nil, _lang)
end

function XiYuanI18n:format_date(ts, format, _lang)
    format = format or "%Y-%m-%d"
    local date = type(ts) == "number" and os.date("*t", ts) or os.date("*t")
    return (format:gsub("%%(.)", function(c)
        if c == "Y" then return string.format("%04d", date.year)
        elseif c == "m" then return string.format("%02d", date.month)
        elseif c == "d" then return string.format("%02d", date.day)
        elseif c == "H" then return string.format("%02d", date.hour)
        elseif c == "M" then return string.format("%02d", date.min)
        elseif c == "S" then return string.format("%02d", date.sec)
        end
        return "%" .. c
    end))
end

function XiYuanI18n:format_percent(value, options, lang)
    options = options or {}
    if (options.as_percent ~= false) and value <= 1 then value = value * 100 end
    return self:format_number(value, { decimals = options.decimals or 1 }, lang) .. "%"
end

return XiYuanI18n
