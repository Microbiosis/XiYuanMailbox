--[[
XiYuanSpellChecker.lua - XiYuan Mailbox 拼写检查器

汐源邮箱 - 潮汐之源，连接无限

拼写检查器，提供拼写检查和建议功能。
]]

local XiYuanDictionary = require("xiyan.spell.XiYuanDictionary")
local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local XiYuanSpellChecker = {}
XiYuanSpellChecker.__index = XiYuanSpellChecker

-- 检查模式
XiYuanSpellChecker.MODE = {
    BASIC = "basic",           -- 基础检查
    STRICT = "strict",        -- 严格检查
    NATURAL = "natural",      -- 自然语言检查
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建拼写检查器实例
-- @tparam table options 配置选项
-- @treturn XiYuanSpellChecker 检查器实例
function XiYuanSpellChecker.new(options)
    local self = setmetatable({}, XiYuanSpellChecker)

    options = options or {}

    -- 词典
    self._dictionary = XiYuanDictionary.new({
        dict_dir = options.dict_dir,
        user_dict_path = options.user_dict_path,
        language = options.language,
    })

    -- 配置
    self._mode = options.mode or XiYuanSpellChecker.MODE.BASIC
    self._case_sensitive = options.case_sensitive or false
    self._check_numbers = options.check_numbers or false
    self._check_urls = options.check_urls or true
    self._check_emails = options.check_emails or true
    self._min_word_length = options.min_word_length or 2
    self._max_suggestions = options.max_suggestions or 5
    self._ignore_capitalized = options.ignore_capitalized or true

    -- 忽略模式
    self._ignore_patterns = {}
    self:_load_default_ignore_patterns()

    return self
end

--- 初始化拼写检查器
-- @treturn boolean, string 初始化结果和错误信息
function XiYuanSpellChecker:init()
    -- 初始化已在新函数中完成
    return true
end

------------------------------------------------------------------------------
-- 默认忽略模式
------------------------------------------------------------------------------

--- 加载默认忽略模式
-- @local
function XiYuanSpellChecker:_load_default_ignore_patterns()
    -- 忽略常见模式
    self:add_ignore_pattern("%d+")  -- 数字
    self:add_ignore_pattern("https?://[%w%-%.%_]+")  -- URL
    self:add_ignore_pattern("[%w%+%-%.]+@[%w%+%-%.%_]+")  -- 邮箱
    self:add_ignore_pattern("0x[%da-fA-F]+")  -- 十六进制
    self:add_ignore_pattern("<[^>]+>")  -- HTML 标签
    self:add_ignore_pattern("&[%w#]+;")  -- HTML 实体
end

--- 添加忽略模式
-- @tparam string pattern Lua 模式
function XiYuanSpellChecker:add_ignore_pattern(pattern)
    table.insert(self._ignore_patterns, pattern)
end

--- 清除忽略模式
function XiYuanSpellChecker:clear_ignore_patterns()
    self._ignore_patterns = {}
end

------------------------------------------------------------------------------
-- 核心检查
------------------------------------------------------------------------------

--- 检查文本
-- @tparam string text 文本
-- @tparam table options 选项
-- @treturn table 检查结果
function XiYuanSpellChecker:check_text(text, options)
    options = options or {}
    local mode = options.mode or self._mode

    local result = {
        text = text,
        errors = {},
        suggestions = {},
        stats = {
            words_checked = 0,
            errors_found = 0,
            words_skipped = 0,
        },
    }

    -- 提取单词
    local words = self:_extract_words(text, options)

    -- 检查每个单词
    for _, word_info in ipairs(words) do
        result.stats.words_checked = result.stats.words_checked + 1

        -- 跳过不需要检查的词
        if self:_should_skip(word_info.word) then
            result.stats.words_skipped = result.stats.words_skipped + 1
        else
            -- 检查拼写
            local is_correct, err = self:_check_word(word_info.word, mode)
            if not is_correct then
                table.insert(result.errors, {
                    word = word_info.word,
                    line = word_info.line,
                    column = word_info.column,
                    offset = word_info.offset,
                    context = word_info.context,
                    error = err,
                })
                result.stats.errors_found = result.stats.errors_found + 1

                -- 获取建议
                local suggestions = self:get_suggestions(word_info.word, options)
                result.suggestions[word_info.word] = suggestions
            end
        end
    end

    return result
end

--- 检查单个单词
-- @tparam string word 单词
-- @tparam string mode 模式
-- @treturn boolean, string|nil 是否正确和错误信息
function XiYuanSpellChecker:_check_word(word, mode)
    mode = mode or self._mode

    -- 检查长度
    if #word < self._min_word_length then
        return true
    end

    -- 检查忽略模式
    if self:_matches_ignore_pattern(word) then
        return true
    end

    -- 标准化
    local normalized = self:_normalize_word(word)

    -- 检查大小写敏感性
    local check_word = self._case_sensitive and word or normalized

    -- 检查词典
    if self._dictionary:has_word(check_word) then
        return true
    end

    -- 特殊模式检查
    if mode == XiYuanSpellChecker.MODE.NATURAL then
        -- 自然语言模式：首字母大写且词典中没有，可能是专有名词
        if self._ignore_capitalized and word:sub(1, 1) == word:sub(1, 1):upper() then
            local lower = normalized:lower()
            if lower ~= word then
                return true
            end
        end
    end

    return false, "Word not found in dictionary"
end

--- 检查单词是否应该跳过
-- @local
-- @tparam string word 单词
-- @treturn boolean 是否跳过
function XiYuanSpellChecker:_should_skip(word)
    -- 太短
    if #word < self._min_word_length then
        return true
    end

    -- 全是数字
    if not self._check_numbers and word:match("^%d+$") then
        return true
    end

    -- 全是符号
    if not word:match("%a") then
        return true
    end

    -- 忽略模式匹配
    if self:_matches_ignore_pattern(word) then
        return true
    end

    return false
end

--- 是否匹配忽略模式
-- @local
-- @tparam string word 单词
-- @treturn boolean 是否匹配
function XiYuanSpellChecker:_matches_ignore_pattern(word)
    for _, pattern in ipairs(self._ignore_patterns) do
        if word:match(pattern) then
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 单词提取
------------------------------------------------------------------------------

--- 提取单词
-- @local
-- @tparam string text 文本
-- @tparam table options 选项
-- @treturn table 单词信息列表
function XiYuanSpellChecker:_extract_words(text, options)
    local words = {}

    -- 按行处理
    local line_num = 1
    local global_offset = 0

    for line in text:gmatch("[^\n]*") do
        local col = 1
        local offset = global_offset

        -- 匹配单词 (字母、数字、下划线的组合)
        for word in line:gmatch("[%w_]+") do
            -- 计算上下文
            local start_pos = line:find(word, 1, true) or 1
            local context_start = math.max(1, start_pos - 20)
            local context = line:sub(context_start, start_pos + #word + 20)

            table.insert(words, {
                word = word,
                line = line_num,
                column = start_pos,
                offset = offset + start_pos,
                context = context,
            })

            col = start_pos + #word
        end

        global_offset = global_offset + #line + 1
        line_num = line_num + 1
    end

    return words
end

--- 标准化单词
-- @local
-- @tparam string word 单词
-- @treturn string 标准化后的单词
function XiYuanSpellChecker:_normalize_word(word)
    -- 移除首尾符号
    word = word:gsub("^[%p_]+", "")
    word = word:gsub("[%p_]+$", "")

    return word
end

------------------------------------------------------------------------------
-- 建议
------------------------------------------------------------------------------

--- 获取建议
-- @tparam string word 单词
-- @tparam table options 选项
-- @treturn table 建议列表
function XiYuanSpellChecker:get_suggestions(word, options)
    options = options or {}
    local limit = options.limit or self._max_suggestions

    word = word:lower()
    local suggestions = {}

    -- 计算编辑距离
    for user_word in pairs(self._dictionary._user_words) do
        local distance = self:_levenshtein_distance(word, user_word)
        if distance <= 2 then
            table.insert(suggestions, {
                word = user_word,
                distance = distance,
                score = 1 / (distance + 1),
            })
        end
    end

    -- 添加常见词的变形
    local common_misspellings = self:_get_common_misspellings(word)
    for _, suggestion in ipairs(common_misspellings) do
        table.insert(suggestions, {
            word = suggestion,
            distance = 1,
            score = 0.9,
        })
    end

    -- 按分数排序
    table.sort(suggestions, function(a, b)
        return a.score > b.score
    end)

    -- 限制数量
    local result = {}
    for i = 1, math.min(limit, #suggestions) do
        table.insert(result, suggestions[i].word)
    end

    return result
end

--- 获取常见拼写错误
-- @local
-- @tparam string word 单词
-- @treturn table 建议列表
function XiYuanSpellChecker:_get_common_misspellings(word)
    -- 常见的英语拼写错误映射
    local misspellings = {
        ["recieve"] = "receive",
        ["beleive"] = "believe",
        ["acheive"] = "achieve",
        ["occured"] = "occurred",
        ["untill"] = "until",
        ["tommorow"] = "tomorrow",
        ["wierd"] = "weird",
        ["seperate"] = "separate",
        ["definately"] = "definitely",
        ["occassion"] = "occasion",
        ["accidently"] = "accidentally",
        ["agressive"] = "aggressive",
        ["comming"] = "coming",
        ["completly"] = "completely",
        ["concious"] = "conscious",
        ["consistant"] = "consistent",
        ["develope"] = "develop",
        ["diffrent"] = "different",
        ["embarass"] = "embarrass",
        ["enviroment"] = "environment",
        ["goverment"] = "government",
        ["harrass"] = "harass",
        ["immediatly"] = "immediately",
        ["independant"] = "independent",
        ["knowlege"] = "knowledge",
        ["liason"] = "liaison",
        ["maintainance"] = "maintenance",
        ["mispell"] = "misspell",
        ["neccessary"] = "necessary",
        ["noticable"] = "noticeable",
        ["occurrance"] = "occurrence",
        ["persistant"] = "persistent",
        ["posession"] = "possession",
        ["prefered"] = "preferred",
        ["privelege"] = "privilege",
        ["priviledge"] = "privilege",
        ["profesional"] = "professional",
        ["recomend"] = "recommend",
        ["relevent"] = "relevant",
        ["succesful"] = "successful",
        ["suprise"] = "surprise",
        ["tendancy"] = "tendency",
        ["thier"] = "their",
        ["tommorow"] = "tomorrow",
        ["truely"] = "truly",
        ["usefull"] = "useful",
        ["writting"] = "writing",
    }

    if misspellings[word] then
        return { misspellings[word] }
    end

    return {}
end

--- 计算编辑距离
-- @local
-- @tparam string s1 字符串1
-- @tparam string s2 字符串2
-- @treturn number 编辑距离
function XiYuanSpellChecker:_levenshtein_distance(s1, s2)
    s1 = s1 or ""
    s2 = s2 or ""

    local len1 = #s1
    local len2 = #s2

    if len1 == 0 then
        return len2
    end
    if len2 == 0 then
        return len1
    end

    -- 创建距离矩阵
    local matrix = {}
    for i = 0, len1 do
        matrix[i] = { [0] = i }
    end
    for j = 0, len2 do
        matrix[0][j] = j
    end

    -- 填充矩阵
    for i = 1, len1 do
        for j = 1, len2 do
            local cost = s1:byte(i) == s2:byte(j) and 0 or 1
            matrix[i][j] = math.min(
                matrix[i - 1][j] + 1,      -- 删除
                matrix[i][j - 1] + 1,      -- 插入
                matrix[i - 1][j - 1] + cost -- 替换
            )
        end
    end

    return matrix[len1][len2]
end

------------------------------------------------------------------------------
-- 自动修复
------------------------------------------------------------------------------

--- 自动修复文本中的拼写错误
-- @tparam string text 文本
-- @tparam table replacements 替换映射
-- @treturn string 修复后的文本
function XiYuanSpellChecker:auto_fix(text, replacements)
    replacements = replacements or {}

    local result = text

    for wrong, correct in pairs(replacements) do
        result = result:gsub(wrong, correct)
        result = result:gsub(wrong:lower(), correct:lower())
        result = result:gsub(wrong:sub(1, 1):upper() .. wrong:sub(2), correct:sub(1, 1):upper() .. correct:sub(2))
    end

    return result
end

--- 从检查结果生成替换映射
-- @tparam table check_result 检查结果
-- @treturn table 替换映射
function XiYuanSpellChecker:generate_fixes(check_result)
    local fixes = {}

    for _, error in ipairs(check_result.errors) do
        local suggestions = check_result.suggestions[error.word]
        if suggestions and #suggestions > 0 then
            fixes[error.word] = suggestions[1]
        end
    end

    return fixes
end

------------------------------------------------------------------------------
-- 词典操作
------------------------------------------------------------------------------

--- 获取词典
-- @treturn XiYuanDictionary 词典
function XiYuanSpellChecker:get_dictionary()
    return self._dictionary
end

--- 添加词到用户词典
-- @tparam string word 词
-- @treturn boolean 是否成功
function XiYuanSpellChecker:add_to_dictionary(word)
    return self._dictionary:add_word(word)
end

--- 从用户词典移除词
-- @tparam string word 词
-- @treturn boolean 是否成功
function XiYuanSpellChecker:remove_from_dictionary(word)
    return self._dictionary:remove_word(word)
end

--- 添加忽略词
-- @tparam string word 词
function XiYuanSpellChecker:add_ignore_word(word)
    self._dictionary:add_ignored(word)
end

--- 清除忽略词
function XiYuanSpellChecker:clear_ignore_words()
    self._dictionary:clear_ignored()
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 设置模式
-- @tparam string mode 模式
function XiYuanSpellChecker:set_mode(mode)
    self._mode = mode
end

--- 获取模式
-- @treturn string 模式
function XiYuanSpellChecker:get_mode()
    return self._mode
end

--- 设置语言
-- @tparam string lang 语言代码
-- @treturn boolean 是否成功
function XiYuanSpellChecker:set_language(lang)
    return self._dictionary:set_language(lang)
end

--- 获取语言
-- @treturn string 语言代码
function XiYuanSpellChecker:get_language()
    return self._dictionary:get_language()
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计信息
-- @treturn table 统计信息
function XiYuanSpellChecker:get_stats()
    return self._dictionary:get_stats()
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSpellChecker
