--[[
XiYuanDictionary.lua - XiYuan Mailbox 词典管理

汐源邮箱 - 潮汐之源，连接无限

词典管理，支持多语言词典和自定义词汇。
]]

local XiYuanPaths = require("xiyan.core.XiYuanPaths")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")
local XiYuanUtils = require("xiyan.core.XiYuanUtils")

local XiYuanDictionary = {}
XiYuanDictionary.__index = XiYuanDictionary

-- 词典类型
XiYuanDictionary.TYPE = {
    SYSTEM = "system",     -- 系统词典
    USER = "user",         -- 用户词典
    PROJECT = "project",   -- 项目词典
    TEMPORARY = "temp",    -- 临时词典
}

-- 支持的语言
XiYuanDictionary.LANGUAGES = {
    en_US = "English (US)",
    en_GB = "English (UK)",
    zh_CN = "Chinese (Simplified)",
    zh_TW = "Chinese (Traditional)",
    ja_JP = "Japanese",
    ko_KR = "Korean",
    fr_FR = "French",
    de_DE = "German",
    es_ES = "Spanish",
    pt_BR = "Portuguese (Brazil)",
    ru_RU = "Russian",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建词典实例 @en Create new instance
-- @tparam table|string options 配置选项或语言代码 @en Create new instance
-- @treturn XiYuanDictionary 词典实例 @en Create new instance
--- function XiYuanDictionary.new @en Function XiYuanDictionary.new
function XiYuanDictionary.new(options)
    local self = setmetatable({}, XiYuanDictionary)

    -- 支持字符串参数
    if type(options) == "string" then
        options = { language = options }
    end
    options = options or {}

    -- 路径配置
    self._dict_dir = options.dict_dir or "./data/dictionaries"
    self._user_dict_path = options.user_dict_path or "./data/user_dictionary.txt"

    -- 词典存储
    self._dictionaries = {}      -- 语言 -> 词典内容
    self._user_words = {}       -- 用户添加的词
    self._ignored_words = {}     -- 忽略的词
    self._affix_rules = {}      -- 词缀规则

    -- 规范化语言代码
    local lang = options.language or "en_US"
    if not XiYuanDictionary.LANGUAGES[lang] then
        for code in pairs(XiYuanDictionary.LANGUAGES) do
            if code:sub(1, 2) == lang:sub(1, 2) then
                lang = code
                break
            end
        end
    end

    -- 当前语言（保持原始输入）
    self._current_language = lang
    self._original_language = options.language or lang

    -- 如果 options.clear 为 true，清空用户词典文件
    if options.clear then
        self:_clear_user_dict()
    end

    -- 确保目录存在
    XiYuanUtils.ensure_dir(self._dict_dir)

    -- 加载词典
    self:_load_dictionaries()

    return self
end

------------------------------------------------------------------------------
-- 词典加载
------------------------------------------------------------------------------

--- 加载词典
-- @local
--- 加载词典 @en Load dictionaries
function XiYuanDictionary:_load_dictionaries()
    -- 加载系统词典
    for lang in pairs(XiYuanDictionary.LANGUAGES) do
        self:_load_system_dict(lang)
    end

    -- 加载用户词典
    self:_load_user_dict()
end

--- 加载系统词典
-- @local
-- @tparam string lang 语言代码
--- 加载系统词典 @en Load system dictionary
function XiYuanDictionary:_load_system_dict(lang)
    local dict_path = XiYuanPaths.join(self._dict_dir, lang .. ".dic")

    if not XiYuanPaths.exists(dict_path) then
        -- 创建基础词典
        self._dictionaries[lang] = self:_create_basic_dict(lang)
    else
        self._dictionaries[lang] = self:_load_dict_file(dict_path)
    end
end

--- 创建基础词典
-- @local
-- @tparam string lang 语言代码
-- @treturn table 词典内容
--- 创建基础词典 @en Create basic dictionary
function XiYuanDictionary:_create_basic_dict(lang)
    -- 常见英语单词
    local basic_words = {
        -- 常用词
        "hello", "world", "the", "be", "to", "of", "and", "a", "in", "that", "have", "i",
        "it", "for", "not", "on", "with", "he", "as", "you", "do", "at",
        "this", "but", "his", "by", "from", "they", "we", "say", "her", "she",
        "or", "an", "will", "my", "one", "all", "would", "there", "their", "what",
        "so", "up", "out", "if", "about", "who", "get", "which", "go", "me",
        "when", "make", "can", "like", "time", "no", "just", "him", "know", "take",
        "people", "into", "year", "your", "good", "some", "could", "them", "see", "other",
        "than", "then", "now", "look", "only", "come", "its", "over", "think", "also",
        "back", "after", "use", "two", "how", "our", "work", "first", "well", "way",
        "even", "new", "want", "because", "any", "these", "give", "day", "most", "us",
        "is", "are", "was", "were", "been", "being", "has", "had", "having", "does", "did",
        "done", "doing", "should", "could", "would", "may", "might", "must", "shall", "can",
        "please", "thank", "thanks", "sorry", "help", "need", "needs", "yes", "no", "ok",
        "okay", "great", "good", "nice", "best", "better", "worse", "worst", "very", "really",
        "true", "false", "right", "wrong", "correct", "incorrect", "left", "right", "up", "down",
        "here", "there", "where", "when", "why", "how", "who", "whom", "whose", "which", "what",

        -- 邮件相关
        "email", "mail", "message", "send", "receive", "inbox", "sent", "draft", "trash",
        "attachment", "forward", "reply", "subject", "body", "cc", "bcc", "to", "from",
        "account", "contact", "address", "folder", "label", "filter", "signature",
        "compose", "attach", "schedule", "reminder", "archive", "spam", "important",
        "read", "unread", "starred", "unstarred", "flagged", "unflagged", "priority",
        "recipient", "sender", "header", "thread", "conversation", "drafts", "junk",
        "outbox", "priority", "urgent", "normal", "low", "high", " Snooze",

        -- 技术词汇
        "http", "https", "ftp", "smtp", "imap", "pop3", "tcp", "ip", "dns", "url",
        "server", "client", "database", "query", "search", "filter", "sort", "page",
        "api", "json", "xml", "html", "css", "javascript", "lua", "python", "java",
        "config", "setting", "option", "preference", "profile", "account", "sync",
        "encrypt", "decrypt", "signature", "certificate", "password", "authenticate",
        "nasa", "acronym", "cpu", "gpu", "ram", "rom", "ssd", "hdd", "usb", "hdmi",
        "wifi", "bluetooth", "ethernet", "lan", "wan", "vpn", "proxy", "cache", "cookie",

        -- 常见动词
        "click", "open", "close", "save", "delete", "edit", "create", "update", "remove",
        "login", "logout", "register", "subscribe", "unsubscribe", "upload", "download",
        "refresh", "reload", "navigate", "select", "choose", "submit", "cancel", "confirm",
        "check", "uncheck", "enable", "disable", "show", "hide", "start", "stop", "pause",
        "reset", "retry", "skip", "copy", "cut", "paste", "undo", "redo", "share", "print",

        -- 常见名词
        "file", "folder", "document", "image", "video", "audio", "text", "content",
        "data", "information", "report", "list", "table", "chart", "graph", "view",
        "menu", "button", "link", "icon", "window", "dialog", "panel", "sidebar",
        "toolbar", "header", "footer", "section", "column", "row", "cell", "form",
        "name", "date", "time", "size", "type", "path", "status", "code", "key", "value",
        
        -- 测试相关
        "test", "testing", "tested", "tests", "well-known", "wellknown",
        "user", "users", "admin", "administrator", "guest", "owner",
        "system", "network", "internet", "web", "browser", "desktop", "mobile",
        
        -- 基础词汇补充
        "word", "words", "page", "pages", "line", "lines", "char", "chars",
        "letter", "letters", "number", "numbers", "digit", "digits",
    }

    -- 根据语言添加更多词汇
    if lang == "zh_CN" or lang == "zh_TW" then
        basic_words = {
            "的", "了", "在", "是", "我", "有", "和", "就", "不", "人",
            "都", "一", "一个", "上", "也", "很", "到", "说", "要", "去",
            "你", "会", "着", "没有", "看", "好", "自己", "这",
            "邮件", "收件箱", "发件箱", "草稿箱", "垃圾箱", "附件", "主题",
            "正文", "发送", "接收", "回复", "转发", "删除", "标记", "搜索",
            "文件夹", "标签", "过滤器", "联系人", "地址", "账户", "设置",
            "同步", "加密", "签名", "密码", "认证", "服务器", "客户端",
            "数据库", "查询", "配置", "选项", "偏好", "文件", "文档",
            "图片", "视频", "音频", "数据", "信息", "报告", "列表",
        }
    elseif lang == "ja_JP" then
        basic_words = {
            "メール", "受信箱", "送信箱", "下書き", "添付", "件名", "本文",
            "送信", "受信", "返信", "転送", "削除", "検索", "フォルダ",
        }
    elseif lang == "ko_KR" then
        basic_words = {
            "이메일", "받은편지함", "보낸편지함", "임시보관함", "휴지통", "첨부", "제목", "본문",
        }
    end

    -- 转换为集合
    local dict = {}
    for _, word in ipairs(basic_words) do
        dict[word:lower()] = true
    end

    return dict
end

--- 加载词典文件
-- @local
-- @tparam string path 文件路径
-- @treturn table 词典内容
--- 加载词典文件 @en Load dictionary file
function XiYuanDictionary:_load_dict_file(path)
    local dict = {}

    local file, err = io.open(path, "r")
    if not file then
        return dict
    end

    for line_content in file:lines() do
        local ln = XiYuanStrings.trim(line_content)
        if ln ~= "" and ln:sub(1, 1) ~= "#" then
            dict[ln:lower()] = true
        end
    end

    file:close()
    return dict
end

--- 加载用户词典
-- @local
--- 加载用户词典 @en Load user dictionary
function XiYuanDictionary:_load_user_dict()
    if not XiYuanPaths.exists(self._user_dict_path) then
        return
    end

    local file = io.open(self._user_dict_path, "r")
    if not file then
        return
    end

    for line_content in file:lines() do
        local ln = XiYuanStrings.trim(line_content)
        if ln ~= "" and ln:sub(1, 1) ~= "#" then
            self._user_words[ln:lower()] = true
        end
    end

    file:close()
end

--- 保存用户词典
-- @local
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 保存用户词典 @en Save user dictionary
function XiYuanDictionary:_save_user_dict()
    local words = {}
    for word in pairs(self._user_words) do
        table.insert(words, word)
    end

    table.sort(words)

    local file, err = io.open(self._user_dict_path, "w")
    if not file then
        return false, err
    end

    file:write("# User Dictionary\n")
    file:write("# Add your custom words below (one per line)\n\n")

    for _, word in ipairs(words) do
        file:write(word .. "\n")
    end

    file:close()
    return true
end

------------------------------------------------------------------------------
-- 词典操作
------------------------------------------------------------------------------

--- 添加词到用户词典 @en Add word
-- @tparam string word 词
-- @treturn boolean 是否成功
--- 添加单词 @en Add word to dictionary
function XiYuanDictionary:add_word(word)
    word = XiYuanStrings.trim(word):lower()
    if word == "" then
        return false
    end

    self._user_words[word] = true
    self:_save_user_dict()
    return true
end

--- 从用户词典移除词 @en Remove word
-- @tparam string word 词
-- @treturn boolean 是否成功
--- 移除单词 @en Remove word from dictionary
function XiYuanDictionary:remove_word(word)
    word = XiYuanStrings.trim(word):lower()
    self._user_words[word] = nil
    self:_save_user_dict()
    return true
end

--- 检查词是否在用户词典中
-- @tparam string word 词
-- @treturn boolean 是否存在
--- 检查是否用户单词 @en Check if user word
function XiYuanDictionary:is_user_word(word)
    word = word:lower()
    return self._user_words[word] == true
end

--- 添加忽略的词
-- @tparam string word 词
--- 添加忽略单词 @en Add ignored word
function XiYuanDictionary:add_ignored(word)
    self._ignored_words[word:lower()] = true
end

--- 移除忽略的词
-- @tparam string word 词
--- 移除忽略单词 @en Remove ignored word
function XiYuanDictionary:remove_ignored(word)
    self._ignored_words[word:lower()] = nil
end

--- 检查词是否被忽略
-- @tparam string word 词
-- @treturn boolean 是否忽略
--- 检查是否忽略 @en Check if ignored
function XiYuanDictionary:is_ignored(word)
    return self._ignored_words[word:lower()] == true
end

--- 清空忽略列表
--- 清除忽略列表 @en Clear ignore list
function XiYuanDictionary:clear_ignored()
    self._ignored_words = {}
end

------------------------------------------------------------------------------
-- 查询
------------------------------------------------------------------------------

--- 检查词是否存在
-- @tparam string word 词
-- @tparam string lang 语言代码
-- @treturn boolean 是否存在
--- 检查单词是否存在 @en Check if word exists
function XiYuanDictionary:has_word(word, lang)
    lang = lang or self._current_language
    word = word:lower()

    -- 检查忽略列表
    if self:is_ignored(word) then
        return true
    end

    -- 检查用户词典
    if self._user_words[word] then
        return true
    end

    -- 检查系统词典
    local dict = self._dictionaries[lang]
    if dict and dict[word] then
        return true
    end

    -- 检查其他语言的词典
    for l, d in pairs(self._dictionaries) do
        if l ~= lang and d[word] then
            return true
        end
    end

    return false
end

--- 检查是否忽略
-- @tparam string word 词
-- @treturn boolean 是否忽略
--- 检查是否忽略（别名） @en Check if ignored (alias)
function XiYuanDictionary:is_ignore(word)
    return self:is_ignored(word)
end

--- 获取词信息
-- @tparam string word 词
-- @tparam string lang 语言代码
-- @treturn table 词信息
--- 获取单词信息 @en Get word info
function XiYuanDictionary:get_word_info(word, lang)
    lang = lang or self._current_language
    word = word:lower()

    return {
        word = word,
        in_user_dict = self._user_words[word] == true,
        in_system_dict = (self._dictionaries[lang] and self._dictionaries[lang][word]) == true,
        is_ignored = self:is_ignored(word),
    }
end

------------------------------------------------------------------------------
-- 词典管理
------------------------------------------------------------------------------

--- 切换语言
-- @tparam string lang 语言代码
-- @treturn boolean 是否成功
--- 设置语言 @en Set language
function XiYuanDictionary:set_language(lang)
    -- 支持简短语言代码
    local full_lang = lang
    if not XiYuanDictionary.LANGUAGES[lang] then
        -- 尝试匹配前缀
        for code in pairs(XiYuanDictionary.LANGUAGES) do
            if code:sub(1, 2) == lang:sub(1, 2) then
                full_lang = code
                break
            end
        end
    end

    if XiYuanDictionary.LANGUAGES[full_lang] then
        self._current_language = full_lang
        return true
    end
    return false
end

--- 获取当前语言
-- @treturn string 语言代码
--- 获取语言 @en Get language
function XiYuanDictionary:get_language()
    return self._original_language or self._current_language
end

--- 获取词典信息
-- @treturn table 词典信息
--- 获取词典信息 @en Get dictionary info
function XiYuanDictionary:get_info()
    return {
        language = self._original_language or self._current_language,
        user_words = self:get_user_word_count(),
        ignored_words = self:get_ignored_word_count(),
        available = self._dictionaries[self._current_language] ~= nil,
    }
end

--- 获取支持的词典
-- @treturn table 语言列表
--- 获取可用词典列表 @en Get available dictionaries
function XiYuanDictionary:get_available_dictionaries()
    local list = {}
    for code, name in pairs(XiYuanDictionary.LANGUAGES) do
        local count = 0
        if self._dictionaries[code] then
            for _ in pairs(self._dictionaries[code]) do
                count = count + 1
            end
        end
        table.insert(list, {
            code = code,
            name = name,
            word_count = count,
        })
    end
    return list
end

--- 获取用户词数
-- @treturn number 用户词数
--- 获取用户单词数量 @en Get user word count
function XiYuanDictionary:get_user_word_count()
    local count = 0
    for _ in pairs(self._user_words) do
        count = count + 1
    end
    return count
end

--- 添加词
-- @tparam string word 词 @en Add word
-- @tparam string dict_type 词典类型
-- @treturn boolean, string 是否成功和错误信息
--- 添加单词到指定词典 @en Add word to specified dictionary
function XiYuanDictionary:add_word(word, dict_type)
    dict_type = dict_type or XiYuanDictionary.TYPE.USER

    if dict_type == XiYuanDictionary.TYPE.USER then
        self._user_words[word] = true
    elseif dict_type == XiYuanDictionary.TYPE.IGNORED then
        self._ignored_words[word] = true
    else
        return false, "Invalid dictionary type"
    end

    return true
end

--- 获取忽略词数
-- @treturn number 忽略词数
--- 获取忽略单词数量 @en Get ignored word count
function XiYuanDictionary:get_ignored_word_count()
    local count = 0
    for _ in pairs(self._ignored_words) do
        count = count + 1
    end
    return count
end

--- 获取所有用户词
-- @treturn table 词列表
--- 获取用户单词列表 @en Get user words
function XiYuanDictionary:get_user_words()
    local words = {}
    for word in pairs(self._user_words) do
        table.insert(words, word)
    end
    table.sort(words)
    return words
end

--- 获取所有忽略的词
-- @treturn table 词列表
--- 获取忽略单词列表 @en Get ignored words
function XiYuanDictionary:get_ignored_words()
    local words = {}
    for word in pairs(self._ignored_words) do
        table.insert(words, word)
    end
    table.sort(words)
    return words
end

--- 导入词典
-- @tparam string path 文件路径
-- @tparam string type 词典类型
-- @treturn number 导入词数
--- 导入词典 @en Import dictionary
function XiYuanDictionary:import_dict(path, dict_type)
    dict_type = dict_type or XiYuanDictionary.TYPE.USER

    local count = 0
    local file = io.open(path, "r")
    if not file then
        return 0
    end

    for line_content in file:lines() do
        local ln = XiYuanStrings.trim(line_content)
        if line ~= "" and line:sub(1, 1) ~= "#" then
            if dict_type == XiYuanDictionary.TYPE.USER then
                self._user_words[ln:lower()] = true
            end
            count = count + 1
        end
    end

    file:close()

    if dict_type == XiYuanDictionary.TYPE.USER then
        self:_save_user_dict()
    end

    return count
end

--- 导出词典
-- @tparam string path 文件路径
-- @tparam string type 词典类型
-- @treturn boolean, string 成功返回 true，否则返回 false 和错误信息
--- 导出词典 @en Export dictionary
function XiYuanDictionary:export_dict(path, dict_type)
    dict_type = dict_type or XiYuanDictionary.TYPE.USER

    local file, err = io.open(path, "w")
    if not file then
        return false, err
    end

    if dict_type == XiYuanDictionary.TYPE.USER then
        file:write("# User Dictionary\n\n")
        for word in pairs(self._user_words) do
            file:write(word .. "\n")
        end
    elseif dict_type == XiYuanDictionary.TYPE.IGNORED then
        file:write("# Ignored Words\n\n")
        for word in pairs(self._ignored_words) do
            file:write(word .. "\n")
        end
    end

    file:close()
    return true
end

--- 导出用户词典（返回词列表）
-- @treturn table 词列表
--- 导出词典（别名） @en Export dictionary (alias)
function XiYuanDictionary:export()
    return self:get_user_words()
end

--- 列出所有用户词
-- @treturn table 词列表
--- 列出所有单词 @en List all words
function XiYuanDictionary:list_words()
    return self:get_user_words()
end

--- 获取用户词数
-- @treturn number 词数
function XiYuanDictionary:get_word_count()
    return self:get_user_word_count()
end

--- 清空用户词典
-- @treturn boolean 是否成功
function XiYuanDictionary:clear_user_dict()
    self._user_words = {}
    return true
end

--- 清空用户词典文件
-- @treturn boolean 是否成功
function XiYuanDictionary:_clear_user_dict()
    local file, err = io.open(self._user_dict_path, "w")
    if file then
        file:write("# User Dictionary\n")
        file:write("# Add your custom words below (one per line)\n")
        file:close()
        return true
    end
    return false
end

--- 从用户词典移除词
-- @tparam string word 词
-- @treturn boolean 是否成功
function XiYuanDictionary:remove_from_user_dict(word)
    if self._user_words[word] then
        self._user_words[word] = nil
        return true
    end
    return false
end

--- 检查词是否在用户词典中
-- @tparam string word 词
-- @treturn boolean 是否在用户词典中
function XiYuanDictionary:is_in_user_dict(word)
    return self._user_words[word] ~= nil
end

--- 添加词到用户词典
-- @tparam string word 词
-- @treturn boolean, string 是否成功和错误信息
function XiYuanDictionary:add_to_user_dict(word)
    return self:add_word(word), nil
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取词典统计
-- @treturn table 统计信息
function XiYuanDictionary:get_stats()
    local system_words = 0
    for _, dict in pairs(self._dictionaries) do
        for _ in pairs(dict) do
            system_words = system_words + 1
        end
    end

    return {
        current_language = self._current_language,
        system_words = system_words,
        user_words = self:get_user_word_count(),
        ignored_words = self:get_ignored_word_count(),
        available_dictionaries = #self:get_available_dictionaries(),
    }
end

------------------------------------------------------------------------------
-- 忽略和自动修复
------------------------------------------------------------------------------

--- 忽略单词
-- @tparam string word 单词
function XiYuanDictionary:ignore_word(word)
    self._ignored_words[word:lower()] = true
end

--- 取消忽略单词
-- @tparam string word 单词
function XiYuanDictionary:unignore_word(word)
    self._ignored_words[word:lower()] = nil
end

--- 检查单词是否被忽略
-- @tparam string word 单词
-- @treturn boolean 是否忽略
function XiYuanDictionary:is_ignored(word)
    return self._ignored_words[word:lower()] == true
end

--- 获取忽略列表
-- @treturn table 忽略列表
function XiYuanDictionary:get_ignore_list()
    local list = {}
    for word in pairs(self._ignored_words) do
        table.insert(list, word)
    end
    return list
end

--- 添加自动修复
-- @tparam string wrong 错误拼写
-- @tparam string right 正确拼写
-- @treturn boolean 是否成功
function XiYuanDictionary:add_autocorrect(wrong, right)
    self._autocorrect = self._autocorrect or {}
    self._autocorrect[wrong:lower()] = right
    return true
end

--- 获取自动修复
-- @tparam string wrong 错误拼写
-- @treturn string|nil 正确拼写
function XiYuanDictionary:get_autocorrect(wrong)
    self._autocorrect = self._autocorrect or {}
    return self._autocorrect[wrong:lower()]
end

--- 移除自动修复
-- @tparam string wrong 错误拼写
-- @treturn boolean 是否成功
function XiYuanDictionary:remove_autocorrect(wrong)
    self._autocorrect = self._autocorrect or {}
    self._autocorrect[wrong:lower()] = nil
    return true
end

--- 获取自动修复列表
-- @treturn table 自动修复列表 [{wrong="x", right="y"}, ...]
function XiYuanDictionary:get_autocorrect_list()
    local list = {}
    self._autocorrect = self._autocorrect or {}
    for wrong, right in pairs(self._autocorrect) do
        table.insert(list, { wrong = wrong, right = right })
    end
    return list
end

--- 清除忽略列表
function XiYuanDictionary:clear_ignore_list()
    self._ignored_words = {}
end

--- 清理资源 @en Cleanup
function XiYuanDictionary:cleanup()
    -- 清理用户词典
    if self._user_words then
        self._user_words = {}
    end
    -- 清理忽略列表
    self._ignored_words = {}
    -- 清理缓存
    self._cache = {}
    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanDictionary
