--[[
XiYuanI18n.lua - 国际化与本地化模块

汐源邮箱 - 潮汐之源，连接无限

提供多语言支持、本地化格式化和翻译功能。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local os = os
local io = io

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanI18n - 国际化模块
-- @type XiYuanI18n
local XiYuanI18n = {}
XiYuanI18n.__index = XiYuanI18n
XiYuanI18n.__name = "XiYuanI18n"

------------------------------------------------------------------------------
-- 内置语言
------------------------------------------------------------------------------

XiYuanI18n.LANG = {
    AUTO = "auto",
    ZH_CN = "zh_CN",
    ZH_TW = "zh_TW",
    EN_US = "en_US",
    EN_GB = "en_GB",
    JA_JP = "ja_JP",
    KO_KR = "ko_KR",
    ES_ES = "es_ES",
    FR_FR = "fr_FR",
    DE_DE = "de_DE",
    RU_RU = "ru_RU",
    PT_BR = "pt_BR",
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
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建国际化实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanI18n 国际化实例 @en Create new instance
--- 初始化国际化 @en Initialize i18n
--- 创建国际化实例 @en Create i18n instance
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanI18n 国际化实例 @en I18n instance
function XiYuanI18n.new(options)
    local self = setmetatable({}, XiYuanI18n)

    options = options or {}

    -- 配置
    self._options = {
        default_lang = options.default_lang or XiYuanI18n.LANG.ZH_CN,
        fallback_lang = options.fallback_lang or XiYuanI18n.LANG.EN_US,
        locale_path = options.locale_path or "./locale",
        auto_detect = options.auto_detect ~= false,
        plural_rule = options.plural_rule or "default",
    }

    -- 状态
    self._current_lang = self._options.default_lang
    self._translations = {}
    self._loaded_locales = {}
    self._plural_forms = {}

    -- 初始化复数规则
    self:_init_plural_rules()

    -- 加载内置翻译
    self:_load_builtin_translations()

    -- 自动检测语言
    if self._options.auto_detect then
        self:detect_language()
    end

    return self
end

------------------------------------------------------------------------------
-- 语言检测
------------------------------------------------------------------------------

--- 检测系统语言
--- 检测系统语言 @en Detect system language
--- 检测语言 @en Detect current language
-- @treturn string 语言代码 @en Language code
function XiYuanI18n:detect_language()
    -- 优先级: 环境变量 > 系统设置 > 默认值

    -- LANG 环境变量
    local lang = os.getenv("LANG") or os.getenv("LC_ALL") or os.getenv("LANGUAGE")
    if lang then
        local detected = self:_parse_locale(lang)
        if detected then
            self._current_lang = detected
            return detected
        end
    end

    -- Windows 语言设置（仅在 Windows 上尝试注册表查询）
    lang = os.getenv("LANG") or os.getenv("LC_MESSAGES")
    if not lang and package.config:sub(1,1) == "\\" then
        -- 读取 Windows 注册表
        local handle = io.popen("reg query \"HKCU\\Control Panel\\International\" /v LocaleName 2>nul")
        if handle then
            local result = handle:read("*a")
            handle:close()
            lang = result:match("LocaleName%s+REG_SZ%s+(%S+)")
            if lang then
                local detected = self:_map_windows_locale(lang)
                if detected then
                    self._current_lang = detected
                    return detected
                end
            end
        end
    end

    self._current_lang = self._options.default_lang
    return self._current_lang
end

--- 解析 locale 字符串
--- 解析语言区域 @en Parse locale string
--- 解析语言标签 @en Parse locale tag
-- @tparam string locale 语言标签 @en Locale tag
-- @treturn table 解析结果 @en Parsed locale
function XiYuanI18n:_parse_locale(locale)
    -- 格式: language_territory.codeset@modifier
    -- 例如: zh_CN.UTF-8, en_US.UTF-8

    -- 提取 language_territory 部分
    locale = locale:gsub("[.@].*", "")
    locale = locale:gsub("-", "_")

    -- 尝试直接匹配
    local upper_locale = locale:upper()
    if XiYuanI18n.LANG[upper_locale] then
        return XiYuanI18n.LANG[upper_locale]  -- 返回规范形式（如 "zh_CN"）
    end

    -- 尝试语言匹配
    local lang, territory = locale:match("^(%a%a)_(%a%a)")
    if lang and territory then
        -- 查找精确匹配
        local code = lang .. "_" .. territory:upper()
        for key, _ in pairs(XiYuanI18n.LANG) do
            if key:lower() == code:lower() then
                return key
            end
        end

        -- 查找语言族匹配
        local family = XiYuanI18n.LANG_FAMILIES[lang:lower()]
        if family and #family > 0 then
            return family[1]
        end
    end

    -- 尝试仅语言匹配
    local lang_only = locale:match("^(%a%a)")
    if lang_only then
        local family = XiYuanI18n.LANG_FAMILIES[lang_only:lower()]
        if family and #family > 0 then
            return family[1]
        end
    end

    return nil
end

--- 映射 Windows locale
--- 映射 Windows 语言 @en Map Windows locale
--- 映射 Windows 语言 @en Map Windows locale
-- @tparam string locale 语言 @en Locale
-- @treturn string 标准语言代码 @en Standard language code
function XiYuanI18n:_map_windows_locale(locale)
    local mapping = {
        ["zh_CN"] = XiYuanI18n.LANG.ZH_CN,
        ["zh_TW"] = XiYuanI18n.LANG.ZH_TW,
        ["zh_HK"] = XiYuanI18n.LANG.ZH_TW,
        ["zh_MO"] = XiYuanI18n.LANG.ZH_TW,
        ["en_US"] = XiYuanI18n.LANG.EN_US,
        ["en_GB"] = XiYuanI18n.LANG.EN_GB,
        ["ja_JP"] = XiYuanI18n.LANG.JA_JP,
        ["ko_KR"] = XiYuanI18n.LANG.KO_KR,
        ["es_ES"] = XiYuanI18n.LANG.ES_ES,
        ["fr_FR"] = XiYuanI18n.LANG.FR_FR,
        ["de_DE"] = XiYuanI18n.LANG.DE_DE,
        ["ru_RU"] = XiYuanI18n.LANG.RU_RU,
        ["pt_BR"] = XiYuanI18n.LANG.PT_BR,
    }

    return mapping[locale] or nil
end

------------------------------------------------------------------------------
-- 语言管理
------------------------------------------------------------------------------

--- 设置语言
-- @tparam string lang 语言代码
--- 设置语言 @en Set language
--- 设置语言 @en Set current language
-- @tparam string lang 语言代码 @en Language code
-- @treturn boolean 是否成功 @en Success
function XiYuanI18n:set_language(lang)
    if lang == XiYuanI18n.LANG.AUTO then
        return self:detect_language()
    end

    if not XiYuanI18n.LANG[lang:upper():gsub("-", "_")] then
        return false, "Unsupported language: " .. lang
    end

    lang = lang:lower()
    self._current_lang = lang

    -- 确保翻译已加载
    self:ensure_loaded(lang)

    return true, nil
end

--- 获取当前语言
-- @treturn string 语言代码
--- 获取当前语言 @en Get current language
--- 获取当前语言 @en Get current language
-- @treturn string 语言代码 @en Language code
function XiYuanI18n:get_language()
    return self._current_lang
end

--- 获取当前语言名称
-- @treturn string 语言显示名称
--- 获取语言名称 @en Get language name
--- 获取语言名称 @en Get language display name
-- @treturn string 语言名称 @en Language name
function XiYuanI18n:get_language_name()
    -- 尝试当前语言
    local name = XiYuanI18n.LANG_NAMES[self._current_lang]
    if name then
        return name
    end

    -- 尝试大写版本
    local upper = self._current_lang:upper()
    name = XiYuanI18n.LANG_NAMES[upper]
    if name then
        return name
    end

    -- 尝试原始大小写格式 (e.g., "zh_CN")
    local lang = self._current_lang:match("^(%a+)_(%a+)")
    if lang then
        local normalized = lang .. "_" .. (self._current_lang:match("_(%a+)$") or ""):upper()
        name = XiYuanI18n.LANG_NAMES[normalized]
        if name then
            return name
        end
    end

    return self._current_lang
end

--- 列出可用语言
-- @treturn table 语言列表
--- 列出支持的语言 @en List supported languages
--- 列出支持的语言 @en List available languages
-- @treturn table 语言列表 @en Language list
function XiYuanI18n:list_languages()
    local langs = {}
    for code, name in pairs(XiYuanI18n.LANG_NAMES) do
        table.insert(langs, {
            code = code,
            name = name,
        })
    end
    return langs
end

--- 检查语言是否支持
-- @tparam string lang 语言代码
-- @treturn boolean 是否支持
--- 检查语言是否支持 @en Check if language supported
--- 检查语言是否支持 @en Check language support
-- @tparam string lang 语言代码 @en Language code
-- @treturn boolean 是否支持 @en Is supported
function XiYuanI18n:is_language_supported(lang)
    return XiYuanI18n.LANG[lang:upper():gsub("-", "_")] ~= nil
end

------------------------------------------------------------------------------
-- 翻译加载
------------------------------------------------------------------------------

--- 确保语言已加载
-- @tparam string lang 语言代码
--- 确保翻译已加载 @en Ensure translations loaded
--- 确保语言已加载 @en Ensure language loaded
-- @tparam string lang 语言代码 @en Language code
function XiYuanI18n:ensure_loaded(lang)
    lang = lang or self._current_lang

    if not self._loaded_locales[lang] then
        self:load_locale(lang)
    end
end

--- 加载语言包
-- @tparam string lang 语言代码
-- @tparam string path 路径（可选）
-- @treturn boolean 是否成功
--- 加载翻译文件 @en Load locale file
--- 加载语言文件 @en Load locale file
-- @tparam string lang 语言代码 @en Language code
-- @tparam string path 文件路径 @en File path
-- @treturn boolean 是否成功 @en Success
function XiYuanI18n:load_locale(lang, path)
    lang = lang or self._current_lang
    path = path or self._options.locale_path

    -- 尝试从文件系统加载
    local locale_file = path .. "/" .. lang .. ".lua"
    local file = io.open(locale_file, "r")
    if file then
        local content = file:read("*a")
        file:close()

        local fn, err = load(content)
        if fn then
            local ok, translations = pcall(fn)
            if ok then
                self._translations[lang] = translations
                self._loaded_locales[lang] = true
                return true
            end
        end
    end

    -- 使用内置翻译
    self:_load_builtin(lang)
    return self._loaded_locales[lang] ~= nil
end

--- 加载内置翻译
--- 加载内置翻译 @en Load built-in translations
--- 加载内置翻译 @en Load builtin translations
function XiYuanI18n:_load_builtin_translations()
    self:_load_builtin("zh_CN")
    self:_load_builtin("en_US")
    self:_load_builtin("ja_JP")
end

--- 加载内置语言
--- 加载内置语言 @en Load built-in language
--- 加载内置语言 @en Load builtin language
-- @tparam string lang 语言代码 @en Language code
function XiYuanI18n:_load_builtin(lang)
    if self._loaded_locales[lang] then
        return
    end

    local translations

    if lang == "zh_CN" or lang == XiYuanI18n.LANG.ZH_CN then
        translations = self:_get_zh_cn()
    elseif lang == "en_US" or lang == XiYuanI18n.LANG.EN_US then
        translations = self:_get_en_us()
    elseif lang == "ja_JP" or lang == XiYuanI18n.LANG.JA_JP then
        translations = self:_get_ja_jp()
    else
        -- 尝试使用默认语言
        translations = self._translations["zh_CN"] or self._translations[XiYuanI18n.LANG.ZH_CN]
    end

    if translations then
        self._translations[lang] = translations
        self._loaded_locales[lang] = true
    end
end

--- 添加翻译
-- @tparam string lang 语言代码
-- @tparam table translations 翻译表
--- 添加翻译 @en Add translations
--- 添加翻译 @en Add translations
-- @tparam string lang 语言代码 @en Language code
-- @tparam table translations 翻译内容 @en Translations
function XiYuanI18n:add_translations(lang, translations)
    if not self._translations[lang] then
        self._translations[lang] = {}
    end

    for key, value in pairs(translations) do
        self._translations[lang][key] = value
    end

    self._loaded_locales[lang] = true
end

--- 合并翻译
-- @tparam string lang 语言代码
-- @tparam table translations 翻译表
--- 合并翻译 @en Merge translations
--- 合并翻译 @en Merge translations
-- @tparam string lang 语言代码 @en Language code
-- @tparam table translations 翻译内容 @en Translations
function XiYuanI18n:merge_translations(lang, translations)
    self:add_translations(lang, translations)
end

------------------------------------------------------------------------------
-- 翻译查询
------------------------------------------------------------------------------

--- 获取翻译
-- @tparam string key 翻译键
-- @tparam table params 参数（可选） @en Translate
-- @tparam string lang 语言代码（可选）
-- @treturn string 翻译文本
--- 翻译文本 @en Translate text
--- 翻译 @en Translate key
-- @tparam string key 翻译键 @en Translation key
-- @tparam[opt] table params 参数 @en Parameters
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 翻译文本 @en Translated text
function XiYuanI18n:translate(key, params, lang)
    lang = lang or self._current_lang

    -- 规范化语言代码
    lang = self:_normalize_lang(lang)

    -- 确保语言已加载
    self:ensure_loaded(lang)

    -- 获取翻译
    local translation = self._translations[lang] and self._translations[lang][key]

    -- 尝试备用语言
    if not translation and lang ~= self._options.fallback_lang then
        local fallback = self:_normalize_lang(self._options.fallback_lang)
        translation = self._translations[fallback] and
                      self._translations[fallback][key]
    end

    -- 使用键名作为默认值
    if not translation then
        translation = key
    end

    -- 替换参数
    if params then
        translation = self:_replace_params(translation, params)
    end

    return translation
end

--- 规范化语言代码
--- 规范化语言代码 @en Normalize language code
--- 规范化语言 @en Normalize language code
-- @tparam string lang 语言代码 @en Language code
-- @treturn string 规范化后的语言代码 @en Normalized code
function XiYuanI18n:_normalize_lang(lang)
    if not lang then return nil end
    -- 如果是 "en_us" 格式，转换为 "en_US"
    local parts = { lang:match("^(%a+)_?(.*)$") }
    if #parts > 1 then
        return parts[1] .. "_" .. parts[2]:upper()
    end
    return lang:lower()
end

--- 别名: t() @en Translate
--- 翻译文本（简写） @en Translate text (shorthand)
--- 翻译（快捷方法） @en Translate key (shortcut)
-- @tparam string key 翻译键 @en Translation key
-- @tparam[opt] table params 参数 @en Parameters
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 翻译文本 @en Translated text
function XiYuanI18n.t(key, params, lang)
    return self:translate(key, params, lang)
end

--- 复数形式翻译
-- @tparam string key 翻译键
-- @tparam number n 数量
-- @tparam table params 参数（可选）
-- @tparam string lang 语言代码（可选）
-- @treturn string 翻译文本
--- 翻译复数形式 @en Translate plural form
--- 复数翻译 @en Translate with plural
-- @tparam string key 翻译键 @en Translation key
-- @tparam number n 数量 @en Count
-- @tparam[opt] table params 参数 @en Parameters
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 翻译文本 @en Translated text
function XiYuanI18n:translate_plural(key, n, params, lang)
    lang = lang or self._current_lang

    -- 规范化语言代码
    lang = self:_normalize_lang(lang)

    -- 确保语言已加载
    self:ensure_loaded(lang)

    -- 获取复数索引
    local plural_index = self:_get_plural_index(n, lang)

    -- 构建复数键
    local plural_key = key .. "." .. plural_index

    -- 获取翻译
    local translation = self._translations[lang] and self._translations[lang][plural_key]

    -- 尝试单数形式
    if not translation then
        translation = self._translations[lang] and self._translations[lang][key]
    end

    -- 尝试备用语言
    if not translation then
        local fallback = self:_normalize_lang(self._options.fallback_lang)
        translation = self._translations[fallback] and
                      self._translations[fallback][plural_key]
    end

    if not translation then
        local fallback = self:_normalize_lang(self._options.fallback_lang)
        translation = self._translations[fallback] and
                      self._translations[fallback][key]
    end

    -- 使用键名作为默认值
    if not translation then
        translation = key
    end

    -- 添加数量参数
    params = params or {}
    params.n = n

    -- 替换参数
    if params then
        translation = self:_replace_params(translation, params)
    end

    return translation
end

--- 别名: tn()
--- 翻译复数形式（简写） @en Translate plural (shorthand)
--- 复数翻译（快捷方法） @en Translate plural (shortcut)
-- @tparam string key 翻译键 @en Translation key
-- @tparam number n 数量 @en Count
-- @tparam[opt] table params 参数 @en Parameters
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 翻译文本 @en Translated text
function XiYuanI18n.tn(key, n, params, lang)
    return self:translate_plural(key, n, params, lang)
end

------------------------------------------------------------------------------
-- 参数替换
------------------------------------------------------------------------------

--- 替换参数
--- 替换参数 @en Replace parameters
-- @tparam string text 文本 @en Text
-- @tparam table params 参数 @en Parameters
-- @treturn string 替换后的文本 @en Replaced text
function XiYuanI18n:_replace_params(text, params)
    for key, value in pairs(params) do
        local placeholder = "{" .. key .. "}"
        text = text:gsub(placeholder, tostring(value))
    end

    -- 处理 {0}, {1} 等数字占位符
    if type(params) == "table" then
        local i = 0
        text = text:gsub("%{%}", function()
            local value = params[i] or params[tostring(i)] or ""
            i = i + 1
            return tostring(value)
        end)
    end

    return text
end

------------------------------------------------------------------------------
-- 复数规则
------------------------------------------------------------------------------

--- 初始化复数规则
--- 初始化复数规则 @en Initialize plural rules
function XiYuanI18n:_init_plural_rules()
    -- 复数规则函数
    self._plural_rules = {
        -- 默认: 英语规则
        default = function(n)
            if n == 1 then return 0 end
            return 1
        end,

        -- 中文: 没有复数
        zh = function(n)
            return 0
        end,

        -- 日语: 没有复数
        ja = function(n)
            return 0
        end,

        -- 韩语: 没有复数
        ko = function(n)
            return 0
        end,

        -- 西班牙语
        es = function(n)
            if n == 1 then return 0 end
            return 1
        end,

        -- 法语
        fr = function(n)
            if n <= 1 then return 0 end
            return 1
        end,

        -- 德语
        de = function(n)
            if n == 1 then return 0 end
            return 1
        end,

        -- 俄语
        ru = function(n)
            local mod10 = n % 10
            local mod100 = n % 100
            if mod10 == 1 and mod100 ~= 11 then
                return 0
            elseif mod10 >= 2 and mod10 <= 4 and (mod100 < 12 or mod100 > 14) then
                return 1
            else
                return 2
            end
        end,

        -- 波兰语
        pl = function(n)
            local mod10 = n % 10
            local mod100 = n % 100
            if n == 1 then
                return 0
            elseif mod10 >= 2 and mod10 <= 4 and (mod100 < 12 or mod100 > 14) then
                return 1
            else
                return 2
            end
        end,
    }
end

--- 获取复数索引
--- 获取复数索引 @en Get plural index
-- @tparam number n 数量 @en Count
-- @tparam string lang 语言代码 @en Language code
-- @treturn number 复数索引 @en Plural index
function XiYuanI18n:_get_plural_index(n, lang)
    -- 提取语言基础代码
    local base_lang = lang:match("^(%a%a)")
    if not base_lang then
        base_lang = "default"
    end

    local rule = self._plural_rules[base_lang] or self._plural_rules.default
    return rule(n)
end

--- 添加复数规则
--- 添加复数规则 @en Add plural rule
-- @tparam string lang 语言代码 @en Language code
-- @tparam function rule_fn 规则函数 @en Rule function
function XiYuanI18n:add_plural_rule(lang, rule_fn)
    self._plural_rules[lang] = rule_fn
end

------------------------------------------------------------------------------
-- 格式化
------------------------------------------------------------------------------

--- 格式化数字
-- @tparam number num 数字
-- @tparam table options 选项 @en Format number
-- @tparam string lang 语言代码（可选）
-- @treturn string 格式化后的数字
--- 格式化数字 @en Format number
-- @tparam number num 数字 @en Number
-- @tparam[opt] table options 选项 @en Options
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 格式化的数字 @en Formatted number
function XiYuanI18n:format_number(num, options, lang)
    lang = lang or self._current_lang
    options = options or {}

    local decimal_sep = options.decimal_sep or "."
    local thousands_sep = options.thousands_sep or ","
    local decimals = options.decimals or 2

    -- 格式化
    local formatted = string.format("%." .. decimals .. "f", num)

    -- 添加千位分隔符
    local integer, fraction = formatted:match("^(%-?%d+)(%.%d+)")
    if integer then
        local sign = ""
        if integer:sub(1, 1) == "-" then
            sign = "-"
            integer = integer:sub(2)
        end

        local result = ""
        while #integer > 3 do
            result = thousands_sep .. integer:sub(-3) .. result
            integer = integer:sub(1, -4)
        end
        result = integer .. result

        formatted = sign .. result .. (fraction or "")
    end

    return formatted
end

--- 格式化货币
-- @tparam number amount 金额
-- @tparam string currency 货币代码
-- @tparam table options 选项 @en Format currency
-- @tparam string lang 语言代码（可选）
-- @treturn string 格式化后的货币
--- 格式化货币 @en Format currency
-- @tparam number amount 金额 @en Amount
-- @tparam string currency 货币代码 @en Currency code
-- @tparam[opt] table options 选项 @en Options
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 格式化的货币 @en Formatted currency
function XiYuanI18n:format_currency(amount, currency, options, lang)
    lang = lang or self._current_lang
    options = options or {}

    local symbols = {
        CNY = "¥",
        USD = "$",
        EUR = "€",
        GBP = "£",
        JPY = "¥",
        KRW = "₩",
        RUB = "₽",
    }

    local symbol = symbols[currency] or currency
    local formatted = self:format_number(amount, { decimals = 2 }, lang)

    local position = options.position or "before"
    if position == "before" then
        return symbol .. formatted
    else
        return formatted .. " " .. symbol
    end
end

--- 格式化日期
-- @tparam number|timestamp ts 时间戳或日期
-- @tparam string format 格式字符串 @en Format date
-- @tparam string lang 语言代码（可选）
-- @treturn string 格式化后的日期
--- 格式化日期 @en Format date
-- @tparam number ts 时间戳 @en Timestamp
-- @tparam[opt] string format 格式 @en Format
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 格式化的日期 @en Formatted date
function XiYuanI18n:format_date(ts, format, lang)
    lang = lang or self._current_lang
    format = format or "%Y-%m-%d"

    -- 获取日期
    local date = type(ts) == "number" and os.date("*t", ts) or os.date("*t")

    -- 星期名称
    local weekdays = {
        full = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" },
        short = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" },
    }

    -- 月份名称
    local months = {
        full = { "January", "February", "March", "April", "May", "June",
                 "July", "August", "September", "October", "November", "December" },
        short = { "Jan", "Feb", "Mar", "Apr", "May", "Jun",
                  "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" },
    }

    -- 本地化
    if lang == XiYuanI18n.LANG.ZH_CN then
        weekdays = {
            full = { "星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六" },
            short = { "日", "一", "二", "三", "四", "五", "六" },
        }
        months = {
            full = { "一月", "二月", "三月", "四月", "五月", "六月",
                     "七月", "八月", "九月", "十月", "十一月", "十二月" },
            short = { "1月", "2月", "3月", "4月", "5月", "6月",
                      "7月", "8月", "9月", "10月", "11月", "12月" },
        }
    end

    -- 单次 gsub 替代 10 次链式调用
    local y, m, d, h, mi, s, wday = date.year, date.month, date.day, date.hour, date.min, date.sec, date.wday
    local wd_short = weekdays.short[wday]
    local wd_full = weekdays.full[wday]
    local mon_short = months.short[m]
    local mon_full = months.full[m]

    return (format:gsub("%%(.)", function(c)
        if c == "Y" then return string.format("%04d", y)
        elseif c == "m" then return string.format("%02d", m)
        elseif c == "d" then return string.format("%02d", d)
        elseif c == "H" then return string.format("%02d", h)
        elseif c == "M" then return string.format("%02d", mi)
        elseif c == "S" then return string.format("%02d", s)
        elseif c == "a" then return wd_short
        elseif c == "A" then return wd_full
        elseif c == "b" then return mon_short
        elseif c == "B" then return mon_full
        end
        return "%" .. c
    end))
end

--- 格式化相对时间
-- @tparam number ts 时间戳
-- @tparam table options 选项 @en Format relative time
-- @tparam string lang 语言代码（可选）
-- @treturn string 相对时间字符串
--- 格式化相对时间 @en Format relative time
-- @tparam number ts 时间戳 @en Timestamp
-- @tparam[opt] table options 选项 @en Options
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 相对时间文本 @en Relative time text
function XiYuanI18n:format_relative(ts, options, lang)
    lang = lang or self._current_lang
    options = options or {}

    local now = os.time()
    local diff = now - ts

    local translations = self._translations[lang] or self._translations[self._options.default_lang] or {}

    local function get(key)
        return translations[key] or key
    end

    if diff < 60 then
        return get("time.just_now")
    elseif diff < 3600 then
        local mins = math.floor(diff / 60)
        return self:translate_plural("time.minutes_ago", mins, { n = mins }, lang)
    elseif diff < 86400 then
        local hours = math.floor(diff / 3600)
        return self:translate_plural("time.hours_ago", hours, { n = hours }, lang)
    elseif diff < 2592000 then
        local days = math.floor(diff / 86400)
        return self:translate_plural("time.days_ago", days, { n = days }, lang)
    elseif diff < 31536000 then
        local months = math.floor(diff / 2592000)
        return self:translate_plural("time.months_ago", months, { n = months }, lang)
    else
        local years = math.floor(diff / 31536000)
        return self:translate_plural("time.years_ago", years, { n = years }, lang)
    end
end

--- 格式化百分比
-- @tparam number value 值 (0-1 或 0-100)
-- @tparam table options 选项
-- @tparam string lang 语言代码（可选）
-- @treturn string 百分比字符串
--- 格式化百分比 @en Format percentage
-- @tparam number value 值 @en Value
-- @tparam[opt] table options 选项 @en Options
-- @tparam[opt] string lang 语言 @en Language
-- @treturn string 格式化的百分比 @en Formatted percentage
function XiYuanI18n:format_percent(value, options, lang)
    lang = lang or self._current_lang
    options = options or {}

    local as_percent = options.as_percent ~= false
    if as_percent and value <= 1 then
        value = value * 100
    end

    local formatted = self:format_number(value, { decimals = options.decimals or 1 }, lang)
    return formatted .. "%"
end

------------------------------------------------------------------------------
-- 内置翻译
------------------------------------------------------------------------------

--- 获取简体中文翻译
function XiYuanI18n:_get_zh_cn()
    return {
        -- 通用
        app_name = "汐源邮箱",
        app_description = "潮汐之源，连接无限",

        -- 按钮
        ["button.ok"] = "确定",
        ["button.cancel"] = "取消",
        ["button.save"] = "保存",
        ["button.delete"] = "删除",
        ["button.edit"] = "编辑",
        ["button.send"] = "发送",
        ["button.reply"] = "回复",
        ["button.forward"] = "转发",
        ["button.compose"] = "撰写",

        -- 邮件夹
        ["folder.inbox"] = "收件箱",
        ["folder.sent"] = "已发送",
        ["folder.drafts"] = "草稿箱",
        ["folder.trash"] = "垃圾箱",
        ["folder.spam"] = "垃圾邮件",
        ["folder.archive"] = "归档",

        -- 状态
        ["status.sending"] = "发送中...",
        ["status.sent"] = "已发送",
        ["status.failed"] = "发送失败",
        ["status.loading"] = "加载中...",
        ["status.saved"] = "已保存",
        ["status.composing"] = "撰写中",

        -- 错误
        ["error.network"] = "网络错误",
        ["error.timeout"] = "连接超时",
        ["error.auth"] = "认证失败",
        ["error.server"] = "服务器错误",
        ["error.unknown"] = "未知错误",

        -- 时间
        ["time.just_now"] = "刚刚",
        ["time.minutes_ago.0"] = "{n} 分钟前",
        ["time.minutes_ago.1"] = "{n} 分钟前",
        ["time.hours_ago.0"] = "{n} 小时前",
        ["time.hours_ago.1"] = "{n} 小时前",
        ["time.days_ago.0"] = "{n} 天前",
        ["time.days_ago.1"] = "{n} 天前",
        ["time.months_ago.0"] = "{n} 个月前",
        ["time.months_ago.1"] = "{n} 个月前",
        ["time.years_ago.0"] = "{n} 年前",
        ["time.years_ago.1"] = "{n} 年前",

        -- 复数
        ["mail.count.0"] = "{n} 封邮件",
        ["mail.count.1"] = "{n} 封邮件",
        ["unread.count.0"] = "{n} 封未读",
        ["unread.count.1"] = "{n} 封未读",
    }
end

--- 获取美式英语翻译
function XiYuanI18n:_get_en_us()
    return {
        -- 通用
        app_name = "XiYuan Mailbox",
        app_description = "Tidal Origins, Connecting Infinity",

        -- 按钮
        ["button.ok"] = "OK",
        ["button.cancel"] = "Cancel",
        ["button.save"] = "Save",
        ["button.delete"] = "Delete",
        ["button.edit"] = "Edit",
        ["button.send"] = "Send",
        ["button.reply"] = "Reply",
        ["button.forward"] = "Forward",
        ["button.compose"] = "Compose",

        -- 邮件夹
        ["folder.inbox"] = "Inbox",
        ["folder.sent"] = "Sent",
        ["folder.drafts"] = "Drafts",
        ["folder.trash"] = "Trash",
        ["folder.spam"] = "Spam",
        ["folder.archive"] = "Archive",

        -- 状态
        ["status.sending"] = "Sending...",
        ["status.sent"] = "Sent",
        ["status.failed"] = "Failed",
        ["status.loading"] = "Loading...",
        ["status.saved"] = "Saved",
        ["status.composing"] = "Composing",

        -- 错误
        ["error.network"] = "Network error",
        ["error.timeout"] = "Connection timeout",
        ["error.auth"] = "Authentication failed",
        ["error.server"] = "Server error",
        ["error.unknown"] = "Unknown error",

        -- 时间
        ["time.just_now"] = "Just now",
        ["time.minutes_ago.0"] = "{n} minute ago",
        ["time.minutes_ago.1"] = "{n} minutes ago",
        ["time.hours_ago.0"] = "{n} hour ago",
        ["time.hours_ago.1"] = "{n} hours ago",
        ["time.days_ago.0"] = "{n} day ago",
        ["time.days_ago.1"] = "{n} days ago",
        ["time.months_ago.0"] = "{n} month ago",
        ["time.months_ago.1"] = "{n} months ago",
        ["time.years_ago.0"] = "{n} year ago",
        ["time.years_ago.1"] = "{n} years ago",

        -- 复数
        ["mail.count.0"] = "{n} mail",
        ["mail.count.1"] = "{n} mails",
        ["unread.count.0"] = "{n} unread",
        ["unread.count.1"] = "{n} unread",
    }
end

--- 获取日语翻译
function XiYuanI18n:_get_ja_jp()
    return {
        -- 通用
        app_name = "汐源メール",
        app_description = "潮汐の源、無限を繋ぐ",

        -- 按钮
        ["button.ok"] = "OK",
        ["button.cancel"] = "キャンセル",
        ["button.save"] = "保存",
        ["button.delete"] = "削除",
        ["button.edit"] = "編集",
        ["button.send"] = "送信",
        ["button.reply"] = "返信",
        ["button.forward"] = "転送",
        ["button.compose"] = "作成",

        -- 邮件夹
        ["folder.inbox"] = "受信箱",
        ["folder.sent"] = "送信済み",
        ["folder.drafts"] = "下書き",
        ["folder.trash"] = "ゴミ箱",
        ["folder.spam"] = "迷惑メール",
        ["folder.archive"] = "アーカイブ",

        -- 状态
        ["status.sending"] = "送信中...",
        ["status.sent"] = "送信完了",
        ["status.failed"] = "送信失敗",
        ["status.loading"] = "読み込み中...",
        ["status.saved"] = "保存済み",
        ["status.composing"] = "作成中",

        -- 错误
        ["error.network"] = "ネットワークエラー",
        ["error.timeout"] = "接続タイムアウト",
        ["error.auth"] = "認証失敗",
        ["error.server"] = "サーバーエラー",
        ["error.unknown"] = "不明なエラー",

        -- 时间
        ["time.just_now"] = "たった今",
        ["time.minutes_ago.0"] = "{n} 分前",
        ["time.minutes_ago.1"] = "{n} 分前",
        ["time.hours_ago.0"] = "{n} 時間前",
        ["time.hours_ago.1"] = "{n} 時間前",
        ["time.days_ago.0"] = "{n} 日前",
        ["time.days_ago.1"] = "{n} 日前",
        ["time.months_ago.0"] = "{n} ヶ月前",
        ["time.months_ago.1"] = "{n} ヶ月前",
        ["time.years_ago.0"] = "{n} 年前",
        ["time.years_ago.1"] = "{n} 年前",

        -- 复数 (日语没有复数)
        ["mail.count.0"] = "{n} 件のメール",
        ["mail.count.1"] = "{n} 件のメール",
        ["unread.count.0"] = "{n} 件の未読",
        ["unread.count.1"] = "{n} 件の未読",
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanI18n
