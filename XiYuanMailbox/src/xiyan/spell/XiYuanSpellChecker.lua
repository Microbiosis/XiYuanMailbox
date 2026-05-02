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
    NORMAL = "normal",       -- 普通检查
    STRICT = "strict",       -- 严格检查
    RELAXED = "relaxed",     -- 宽松检查
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建拼写检查器实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanSpellChecker 检查器实例 @en Create new instance
--- 初始化拼写检查器 @en Initialize spell checker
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
    self._mode = options.mode or XiYuanSpellChecker.MODE.NORMAL
    self._case_sensitive = options.case_sensitive or false
    self._check_numbers = options.check_numbers or true
    self._check_urls = options.check_urls or true
    self._check_emails = options.check_emails or true
    self._min_word_length = options.min_word_length or 2
    self._max_suggestions = options.max_suggestions or 5
    self._ignore_capitalized = options.ignore_capitalized or true

    -- 忽略模式
    self._ignore_patterns = {}
    self:_load_default_ignore_patterns()

    -- 编辑距离成本
    self._costs = {
        insertion = 1,
        deletion = 1,
        substitution = 1,
        transposition = 1,
    }

    -- 性能统计
    self._stats = {
        checks = 0,
        errors_found = 0,
        suggestions_generated = 0,
        avg_suggestion_time = 0,
    }

    return self
end

--- 初始化拼写检查器 @en Initialize
-- @treturn boolean, string 初始化结果和错误信息 @en Initialize
--- 初始化 @en Initialize
function XiYuanSpellChecker:init()
    -- 初始化已在新函数中完成
    return true
end

------------------------------------------------------------------------------
-- 默认忽略模式
------------------------------------------------------------------------------

--- 加载默认忽略模式
-- @local
--- 加载默认忽略模式 @en Load default ignore patterns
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
--- 添加忽略模式 @en Add ignore pattern
function XiYuanSpellChecker:add_ignore_pattern(pattern)
    table.insert(self._ignore_patterns, pattern)
end

--- 清除忽略模式
--- 清除忽略模式 @en Clear ignore patterns
function XiYuanSpellChecker:clear_ignore_patterns()
    self._ignore_patterns = {}
end

------------------------------------------------------------------------------
-- 核心检查
------------------------------------------------------------------------------

--- 检查单词
-- @tparam string word 单词
-- @tparam string mode 检查模式
-- @treturn boolean, string|nil 是否正确，错误信息
--- 检查单词拼写 @en Check word spelling
function XiYuanSpellChecker:check_word(word, mode)
    mode = mode or self._mode
    return self:_check_word(word, mode)
end


--- 检查文本
-- @tparam string text 文本
-- @tparam table options 选项
-- @treturn table 检查结果
--- 检查文本拼写 @en Check text spelling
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

--- 获取建议
-- @tparam string word 单词 @en Get suggestions
-- @tparam table options 选项
-- @treturn table 建议列表
--- 获取建议 @en Get spelling suggestions
function XiYuanSpellChecker:get_suggestions(word, options)
    options = options or {}

    -- 简单实现：返回编辑距离最小的词
    local suggestions = {}
    local max_suggestions = options.max_suggestions or self._max_suggestions

    -- 从词典获取所有词
    local dict_words = self._dictionary:get_all_words()

    -- 计算编辑距离并排序
    for _, dict_word in ipairs(dict_words) do
        local distance = self:_edit_distance(word, dict_word)
        if distance <= 2 then
            table.insert(suggestions, {
                word = dict_word,
                distance = distance,
            })
        end
    end

    -- 按距离排序
    table.sort(suggestions, function(a, b)
        return a.distance < b.distance
    end)

    -- 限制数量
    while #suggestions > max_suggestions do
        table.remove(suggestions)
    end

    return suggestions
end

--- 检查单个单词
-- @tparam string word 单词
-- @tparam string mode 模式
-- @treturn boolean, string|nil 是否正确和错误信息
--- 内部检查单词 @en Internal check word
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
    if mode == XiYuanSpellChecker.MODE.RELAXED then
        -- 宽松模式：忽略首字母大写的单词（可能是专有名词）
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
--- 检查是否应跳过 @en Check if should skip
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
--- 匹配忽略模式 @en Match ignore pattern
function XiYuanSpellChecker:_matches_ignore_pattern(word)
    for _, pattern in ipairs(self._ignore_patterns) do
        -- 检查整个单词是否完全匹配模式
        if word:match('^' .. pattern .. '$') then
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
--- 提取单词 @en Extract words from text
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
--- 规范化单词 @en Normalize word
function XiYuanSpellChecker:_normalize_word(word)
    -- 移除首尾符号
    word = word:gsub("^[%p_]+", "")
    word = word:gsub("[%p_]+$", "")

    -- 移除数字（保留字母部分用于词典检查）
    if self._check_numbers then
        -- 如果启用数字检查，移除数字但保留单词主体
        local letters_only = word:gsub("%d+", "")
        if letters_only ~= "" then
            return letters_only
        end
    end

    return word
end

------------------------------------------------------------------------------
-- 建议
------------------------------------------------------------------------------

--- 获取建议
-- @tparam string word 单词 @en Get suggestions
-- @tparam table options 选项
-- @treturn table 建议列表
--- get suggestions @en Get suggestions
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
--- 获取常见拼写错误 @en Get common misspellings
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
--- 计算编辑距离 @en Calculate Levenshtein distance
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
--- 自动修复拼写错误 @en Auto fix spelling errors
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
--- 生成修复建议 @en Generate fix suggestions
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
--- 获取词典 @en Get dictionary
function XiYuanSpellChecker:get_dictionary()
    return self._dictionary
end

--- 添加词到用户词典
-- @tparam string word 词
-- @treturn boolean 是否成功
--- 添加到词典 @en Add word to dictionary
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
-- 扩展方法 (测试需要)
------------------------------------------------------------------------------

--- 忽略单词
-- @tparam string word 单词
function XiYuanSpellChecker:ignore_word(word)
    self._dictionary:ignore_word(word)
end

--- 忽略多个单词
-- @tparam table words 单词列表
-- @treturn boolean 是否成功
function XiYuanSpellChecker:ignore_words(words)
    if not words then return false end
    for _, word in ipairs(words) do
        self._dictionary:ignore_word(word)
    end
    return true
end

--- 获取忽略列表
-- @treturn table 忽略列表
function XiYuanSpellChecker:get_ignore_list()
    return self._dictionary:get_ignore_list()
end

--- 自动修复文本
-- @tparam string text 文本
-- @treturn string 修复后的文本
function XiYuanSpellChecker:autocorrect_text(text)
    local corrections = self._dictionary:get_autocorrect_list()
    local result = text
    for _, correction in ipairs(corrections) do
        result = result:gsub(correction.wrong, correction.right)
    end
    return result
end

--- 获取自动修复词
-- @treturn table 自动修复词列表
function XiYuanSpellChecker:get_autocorrect_words()
    return self._dictionary:get_autocorrect_list()
end

--- 添加自动修复
-- @tparam string wrong 错误拼写
-- @tparam string right 正确拼写
-- @treturn boolean 是否成功
function XiYuanSpellChecker:add_autocorrect(wrong, right)
    return self._dictionary:add_autocorrect(wrong, right)
end

--- 批量添加自动修复
-- @tparam table corrections 修复列表 [{wrong="x", right="y"}, ...]
-- @treturn boolean 是否成功
function XiYuanSpellChecker:add_autocorrect_batch(corrections)
    if not corrections then return false end
    for _, correction in ipairs(corrections) do
        self._dictionary:add_autocorrect(correction.wrong, correction.right)
    end
    return true
end

--- 设置检查模式
-- @tparam string mode 模式
function XiYuanSpellChecker:set_check_mode(mode)
    self._mode = mode
end

--- 获取检查模式
-- @treturn string 模式
function XiYuanSpellChecker:get_check_mode()
    return self._mode
end

--- 设置最大建议数
-- @tparam number max 最大建议数
function XiYuanSpellChecker:set_max_suggestions(max)
    self._max_suggestions = max or 5
end

--- 获取最大建议数
-- @treturn number 最大建议数
function XiYuanSpellChecker:get_max_suggestions()
    return self._max_suggestions or 5
end

--- 设置建议阈值
-- @tparam number threshold 阈值
function XiYuanSpellChecker:set_suggestion_threshold(threshold)
    self._suggestion_threshold = threshold or 0.5
end

--- 获取建议阈值
-- @treturn number 阈值
function XiYuanSpellChecker:get_suggestion_threshold()
    return self._suggestion_threshold or 0.5
end

--- 获取模式描述
-- @treturn string 模式描述
function XiYuanSpellChecker:get_mode_description()
    local mode = self._mode or XiYuanSpellChecker.MODE.NORMAL
    if mode == XiYuanSpellChecker.MODE.STRICT then
        return "Strict mode: All words must be in dictionary"
    elseif mode == XiYuanSpellChecker.MODE.RELAXED then
        return "Relaxed mode: Only critical errors are flagged"
    else
        return "Normal mode: Standard spell checking"
    end
end

--- 获取性能统计
-- @treturn table 性能统计
function XiYuanSpellChecker:get_performance_stats()
    return {
        words_checked = self._stats.words_checked or 0,
        errors_found = self._stats.errors_found or 0,
        suggestions_generated = self._stats.suggestions_generated or 0,
    }
end

--- 重置性能统计
function XiYuanSpellChecker:reset_performance_stats()
    self._stats.words_checked = 0
    self._stats.errors_found = 0
    self._stats.suggestions_generated = 0
end

--- 获取错误历史
-- @treturn table 错误历史
function XiYuanSpellChecker:get_error_history()
    return self._error_history or {}
end

--- 清除错误历史
function XiYuanSpellChecker:clear_error_history()
    self._error_history = {}
end

--- 获取常见错误
-- @tparam number limit 限制数量
-- @treturn table 常见错误列表
function XiYuanSpellChecker:get_common_errors(limit)
    limit = limit or 10
    local history = self._error_history or {}
    local counts = {}
    for _, word in ipairs(history) do
        counts[word] = (counts[word] or 0) + 1
    end
    local sorted = {}
    for word, count in pairs(counts) do
        table.insert(sorted, { word = word, count = count })
    end
    table.sort(sorted, function(a, b) return a.count > b.count end)
    local result = {}
    for i = 1, math.min(limit, #sorted) do
        table.insert(result, sorted[i])
    end
    return result
end

--- 高亮错误
-- @tparam string text 文本
-- @tparam table errors 错误列表
-- @treturn string 高亮后的文本
function XiYuanSpellChecker:highlight_errors(text, errors)
    if not errors or #errors == 0 then
        return text
    end
    local result = text
    for _, error in ipairs(errors) do
        result = result:gsub(error.word, "<<" .. error.word .. ">>")
    end
    return result
end

--- 获取插入成本
-- @treturn number 插入成本
function XiYuanSpellChecker:get_insertion_cost()
    return self._costs.insertion or 1
end

--- 获取删除成本
-- @treturn number 删除成本
function XiYuanSpellChecker:get_deletion_cost()
    return self._costs.deletion or 1
end

--- 获取替换成本
-- @treturn number 替换成本
function XiYuanSpellChecker:get_substitution_cost()
    return self._costs.substitution or 1
end

--- 获取转置成本
-- @treturn number 转置成本
function XiYuanSpellChecker:get_transposition_cost()
    return self._costs.transposition or 0
end

--- 设置成本
-- @tparam table costs 成本表
function XiYuanSpellChecker:set_costs(costs)
    if costs.insertion then self._costs.insertion = costs.insertion end
    if costs.deletion then self._costs.deletion = costs.deletion end
    if costs.substitution then self._costs.substitution = costs.substitution end
    if costs.transposition then self._costs.transposition = costs.transposition end
    return true
end

--- 获取编辑距离
-- @tparam string word1 单词1
-- @tparam string word2 单词2
-- @treturn number 编辑距离
function XiYuanSpellChecker:get_edit_distance(word1, word2)
    return self:_levenshtein_distance(word1, word2)
end

--- 获取建议数量
-- @tparam string word 单词
-- @treturn number 建议数量
function XiYuanSpellChecker:get_suggestion_count(word)
    local suggestions = self:get_suggestions(word)
    return #suggestions
end

--- 获取版本 @en Get version
-- @treturn string 版本
function XiYuanSpellChecker:get_version()
    return "1.0.0"
end

--- 健康检查
-- @treturn boolean 是否健康
function XiYuanSpellChecker:health_check()
    return self._dictionary ~= nil
end

--- 清除历史
function XiYuanSpellChecker:clear_history()
    self._history = {}
end

--- 导出词典
-- @treturn table 词典内容
function XiYuanSpellChecker:export_dictionary()
    return self._dictionary:export()
end

--- 导入词典
-- @tparam table words 单词列表
-- @treturn boolean 是否成功
function XiYuanSpellChecker:import_dictionary(words)
    if not words then return false end
    for _, word in ipairs(words) do
        self._dictionary:add_word(word)
    end
    return true
end

--- 导出设置
-- @treturn table 设置
function XiYuanSpellChecker:export_settings()
    return {
        language = self:get_language(),
        mode = self:get_mode(),
        max_suggestions = self:get_max_suggestions(),
        threshold = self:get_suggestion_threshold(),
    }
end

--- 导入设置
-- @tparam table settings 设置
-- @treturn boolean 是否成功
function XiYuanSpellChecker:import_settings(settings)
    if not settings then return false end
    if settings.language then self:set_language(settings.language) end
    if settings.mode then self:set_mode(settings.mode) end
    if settings.max_suggestions then self:set_max_suggestions(settings.max_suggestions) end
    if settings.threshold then self:set_suggestion_threshold(settings.threshold) end
    return true
end

--- 重置检查器 @en Reset
function XiYuanSpellChecker:reset()
    self._stats = { words_checked = 0, errors_found = 0, suggestions_generated = 0 }
    self._history = {}
    self._error_history = {}
end

--- 检查多个单词
-- @tparam table words 单词列表
-- @treturn boolean 是否全部正确
function XiYuanSpellChecker:check_words(words)
    if not words then return true end
    for _, word in ipairs(words) do
        local ok = self:check_word(word)
        if not ok then return false end
    end
    return true
end

--- 获取可用语言
-- @treturn table 语言列表
function XiYuanSpellChecker:get_available_languages()
    return { "en", "en_US", "en_GB" }
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计信息
-- @treturn table 统计信息
function XiYuanSpellChecker:get_stats()
    local dict_stats = self._dictionary:get_stats() or {}
    return {
        words_checked = self._stats.words_checked or 0,
        errors_found = self._stats.errors_found or 0,
        suggestions_generated = self._stats.suggestions_generated or 0,
        dictionary_size = dict_stats.word_count or 0,
        user_words = dict_stats.user_word_count or 0,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanSpellChecker
