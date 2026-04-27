--[[
    Character Encoding Detection and Conversion Module
    字符编码检测与转换模块

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Provides charset detection and UTF-8 conversion utilities
    提供字符集检测和UTF-8转换功能

    Supports: UTF-8, GBK, GB2312, GB18030, Big5, EUC-KR, EUC-JP, Shift-JIS, ISO-8859-1
    支持: UTF-8, GBK, GB2312, GB18030, Big5, EUC-KR, EUC-JP, Shift-JIS, ISO-8859-1

    Author: Microbiosis (明微)
    @version 1.1.0  -- Lua 5.5 optimized
]]
local _M = {}
-- ============================================================================
-- Charset Definitions / 字符集定义 (Lua 5.5 const 语义)
-- ============================================================================
-- Common Chinese encodings / 常见中文编码
_G.USE_CHINESE_ENCODINGS = {
    ["gb2312"] = true,
    ["gbk"] = true,
    ["gb18030"] = true,
    ["gb"] = "gbk",
}
-- All supported encodings / 所有支持的编码
local SUPPORTED_ENCODINGS = {
    "utf-8", "utf8",
    "gbk", "gb2312", "gb18030", "gb",
    "big5", "big5-tw",
    "euc-kr", "euc-jp",
    "shift-jis", "sjis",
    "iso-8859-1", "latin1",
    "windows-1252", "cp1252",
    "iso-8859-15",
    "koi8-r", "cp1251",
    "windows-1250", "cp1250",
    "windows-1253", "cp1253",
    "windows-1254", "cp1254",
    "windows-1255", "cp1255",
    "windows-1256", "cp1256",
    "windows-1257", "cp1257",
    "windows-1258", "cp1258",
}
-- Encoding aliases mapping / 编码别名映射
local ENCODING_ALIASES = {
    ["utf8"] = "UTF-8",
    ["gb"] = "GBK",
    ["big5-tw"] = "Big5",
    ["sjis"] = "Shift-JIS",
    ["latin1"] = "ISO-8859-1",
}
-- ============================================================================
-- Statistical Analysis for Charset Detection / 统计编码分析
-- ============================================================================
--[[
    GBK character range patterns
    GBK 字符范围模式
    GBK 双字节范围:
    - 高字节: 0x81-0xFE
    - 低字节: 0x40-0x7E, 0x80-0xFE
]]
local GBK_LEAD_BYTE_RANGE = {0x81, 0xFE}
local GBK_TRAIL_BYTE_RANGE_1 = {0x40, 0x7E}
local GBK_TRAIL_BYTE_RANGE_2 = {0x80, 0xFE}
--[[
    Big5 character range patterns
    Big5 字符范围模式
    高字节: 0xA1-0xF9
    低字节: 0x40-0x7E, 0xA1-0xFE
]]
--[[
    检测字节是否在范围内
    @param byte number 字节值 (0-255)
    @param range table 范围 {min, max}
    @return boolean 是否在范围内
]]
local function byte_in_range(byte, range)
    return byte >= range[1] and byte <= range[2]
end
--[[
    统计 GBK 字符数量
    @param data string 二进制数据
    @return number GBK字符数
    @return number 总有效字节数
]]
local function count_gbk_chars(data)
    local gbk_count = 0
    local valid_bytes = 0
    local i = 1
    local len = #data

    while i <= len do
        local b = string.byte(data, i)

        -- 检查是否是 GBK 引导字节
        if byte_in_range(b, GBK_LEAD_BYTE_RANGE) and i < len then
            local b2 = string.byte(data, i + 1)
            local is_valid = byte_in_range(b2, GBK_TRAIL_BYTE_RANGE_1) or
                           byte_in_range(b2, GBK_TRAIL_BYTE_RANGE_2)
            if is_valid then
                gbk_count = gbk_count + 1
                valid_bytes = valid_bytes + 2
                i = i + 2
            else
                valid_bytes = valid_bytes + 1
                i = i + 1
            end
        else
            valid_bytes = valid_bytes + 1
            i = i + 1
        end
    end

    return gbk_count, valid_bytes
end
--[[
    统计 Big5 字符数量
    @param data string 二进制数据
    @return number Big5字符数
]]
local function count_big5_chars(data)
    local big5_count = 0
    local i = 1
    local len = #data

    while i <= len do
        local b = string.byte(data, i)

        -- Big5 高字节范围
        if b >= 0xA1 and b <= 0xF9 and i < len then
            local b2 = string.byte(data, i + 1)
            -- Big5 低字节范围
            if (b2 >= 0x40 and b2 <= 0x7E) or (b2 >= 0xA1 and b2 <= 0xFE) then
                big5_count = big5_count + 1
                i = i + 2
            else
                i = i + 1
            end
        else
            i = i + 1
        end
    end

    return big5_count
end
--[[
    计算字节分布
    @param data string 二进制数据
    @return table 每字节值的计数
]]
local function byte_distribution(data)
    -- Lua 5.5: 预分配表内存，256个可能的字节值
    local dist = {}
    for i = 1, #data do
        local b = string.byte(data, i)
        dist[b] = (dist[b] or 0) + 1
    end
    return dist
end
-- ============================================================================
-- Charset Detection Functions / 字符集检测函数
-- ============================================================================
--[[
    从 Content-Type header 提取字符集
    Extract charset from Content-Type header
    @param content_type string Content-Type header 值
    @return string|nil 检测到的字符集
]]
function _M.extract_from_content_type(content_type)
    if not content_type or type(content_type) ~= "string" then
        return nil
    end

    -- 匹配 charset="xxx" 或 charset='xxx' 或 charset=xxx
    local charset = content_type:match('[Cc][Hh][Aa][Rr][Ss][Ee][Tt]%s*=%s*"([^"]+)"')
    if charset then
        return charset
    end

    charset = content_type:match("[Cc][Hh][Aa][Rr][Ss][Ee][Tt]%s*=%s*'([^']+)'")
    if charset then
        return charset
    end

    charset = content_type:match("[Cc][Hh][Aa][Rr][Ss][Ee][Tt]%s*=%s*([^;%s]+)")
    if charset then
        return charset
    end

    return nil
end
--[[
    从 HTML meta 标签提取字符集
    Extract charset from HTML meta tag
    @param html string HTML 内容
    @return string|nil 检测到的字符集
]]
function _M.extract_from_meta(html)
    if not html or type(html) ~= "string" then
        return nil
    end

    -- 匹配 <meta charset="xxx">
    local charset = html:match('<meta%s+[^>]*charset%s*=%s*"([^"]+)"')
    if charset then
        return charset
    end

    -- 匹配 <meta charset='xxx'>
    charset = html:match("<meta%s+[^>]*charset%s*=%s*'([^']+)'")
    if charset then
        return charset
    end

    -- 匹配 <meta _http-equiv="Content-Type" content="text/html; charset=xxx">
    charset = html:match('<meta%s+[^>]*content%s*=%s*"[^"]*charset%s*=%s*([^"]+)"')
    if charset then
        return charset
    end

    charset = html:match("<meta%s+[^>]*content%s*=%s*'[^']*charset%s*=%s*([^']+)'")
    if charset then
        return charset
    end

    -- 匹配 <meta _http-equiv="Content-Type" content="text/html; charset=xxx">
    charset = html:match('[Cc][Hh][Aa][Rr][Ss][Ee][Tt]%s*=%s*([^"\'%s;>]+)')

    return charset
end
--[[
    标准化字符集名称
    Normalize charset name
    @param charset string 原始字符集名称
    @return string 标准化后的字符集名称
]]
function _M.normalize_charset(charset)
    if not charset or type(charset) ~= "string" then
        return "UTF-8"
    end

    -- 去除空格并转小写
    charset = charset:gsub("%s+", ""):lower()

    -- 检查别名映射
    if ENCODING_ALIASES[charset] then
        return ENCODING_ALIASES[charset]
    end

    -- 首字母大写
    charset = charset:sub(1, 1):upper() .. charset:sub(2)

    return charset
end
--[[
    检测字符编码 (智能统计方法)
    Detect character encoding using statistical analysis
    智能统计方法检测字符编码

    @param data string 输入数据
    @return string 检测到的字符集名称
    @return number 置信度 (0-1)
]]
function _M.detect_charset(data)
    if not data or #data == 0 then
        return "UTF-8", 1.0
    end

    -- 首先检查是否是有效的 UTF-8
    local is_valid_utf8 = _M.validate_utf8(data)
    if is_valid_utf8 then
        return "UTF-8", 0.95
    end

    -- 统计各编码的可能性
    local scores = {}

    -- 检测 GBK 字符密度
    local gbk_count, valid_bytes = count_gbk_chars(data)
    if valid_bytes > 0 then
        local gbk_ratio = gbk_count / valid_bytes
        if gbk_ratio > 0.05 then  -- 超过5%认为可能是GBK
            scores["GBK"] = gbk_ratio * 0.9
            scores["GB2312"] = gbk_ratio * 0.8
        end
    end

    -- 检测 Big5 字符密度
    local big5_count = count_big5_chars(data)
    if #data > 0 then
        local big5_ratio = big5_count / #data
        if big5_ratio > 0.03 then
            scores["Big5"] = big5_ratio * 0.85
        end
    end

    -- 字节分布分析
    local dist = byte_distribution(data)

    -- 检测 ISO-8859-1 (西欧字符)
    local high_bytes = 0
    for b = 0x80, 0xFF do
        high_bytes = high_bytes + (dist[b] or 0)
    end
    if #data > 0 then
        local latin1_ratio = high_bytes / #data
        if latin1_ratio > 0.1 and not scores["GBK"] then
            scores["ISO-8859-1"] = latin1_ratio * 0.7
        end
    end

    -- 选择最高分的编码
    local best_charset = "UTF-8"
    local best_score = 0.3  -- 默认UTF-8基础分

    for charset, score in pairs(scores) do
        if score > best_score then
            best_score = score
            best_charset = charset
        end
    end

    return best_charset, best_score
end
--[[
    验证 UTF-8 编码
    Validate UTF-8 encoding
    @param data string 输入数据
    @return boolean 是否为有效UTF-8
    @return number 第一个无效字节位置 (可选)
    @version Refactored to use Lua 5.3+ utf8 library
]]
function _M.validate_utf8(data)
    if not data then
        return false, 1
    end

    -- Use utf8 library for validation (Lua 5.3+)
    -- 使用utf8库进行验证
    local err_pos = utf8.len(data)

    if err_pos then
        -- utf8.len returns nil and error position (1-based byte index) on invalid input
        -- utf8.len在无效输入时返回nil和错误位置（1-based字节索引）
        return false, err_pos
    end

    -- Additional validation: check for invalid sequences using utf8.codes
    -- 额外验证：使用utf8.codes检查无效序列
    for byte_idx, codepoint in utf8.codes(data) do
        -- Check for surrogate pairs (U+D800-U+DFFF) - invalid in UTF-8
        -- 检查代理对 (U+D800-U+DFFF) - 在UTF-8中无效
        if codepoint >= 0xD800 and codepoint <= 0xDFFF then
            return false, byte_idx
        end
    end

    return true, 0
end
-- ============================================================================
-- Charset Conversion Functions / 字符集转换函数
-- ============================================================================
--[[
    检测 iconv 是否可用
    Check if iconv is available
    @return boolean, table 是否可用, iconv模块
]]
local function check_iconv()
    local success, iconv = pcall(require, "iconv")
    if success then
        return true, iconv
    end
    -- 尝试 luajit-iconv
    success, iconv = pcall(require, "luajit-iconv")
    if success then
        return true, iconv
    end
    return false, nil
end
--[[
    转换为 UTF-8
    Convert text to UTF-8 encoding

    @param data string 输入数据
    @param source_charset string 源字符集 (可选，自动检测)
    @return string|nil 转换后的UTF-8数据
    @return string|nil 错误信息
    @return string 检测/使用的字符集
]]
function _M.convert_to_utf8(data, source_charset)
    if not data or #data == 0 then
        return "", nil, "UTF-8"
    end

    -- 如果指定了源字符集，先标准化
    if source_charset then
        source_charset = _M.normalize_charset(source_charset)
    else
        -- 自动检测字符集
        source_charset = _M.detect_charset(data)
    end

    -- 如果已经是UTF-8
    if source_charset == "UTF-8" or source_charset == "UTF8" then
        local is_valid = _M.validate_utf8(data)
        if is_valid then
            return data, nil, "UTF-8"
        end
    end

    -- 尝试使用 iconv 转换
    local has_iconv, iconv = check_iconv()

    if has_iconv then
        local cd, err = iconv.open("UTF-8", source_charset)
        if not cd then
            return data, "iconv open failed: " .. (err or "unknown"), source_charset
        end

        local result, _ = cd:iconv(data)
        cd:close()

        if result then
            return result, nil, source_charset
        else
            return data, "iconv conversion failed: " .. (err or "unknown"), source_charset
        end
    end

    -- 无 iconv 时的降级处理
    local logger = nil
    pcall(function()
        logger = require("xiyuan.core.logger")
    end)

    local warning_msg = string.format(
        "iconv not available, assuming data is valid %s. Install lua-iconv for proper conversion.",
        source_charset
    )

    if logger then
        pcall(function()
            logger.warn("Charset", warning_msg)
        end)
    end

    -- 返回原始数据，标记为原始编码
    -- 注意：这种情况下非ASCII字符可能显示异常
    return data, warning_msg, source_charset
end
--[[
    批量转换字符串数组
    Batch convert string array
    @param strings table 字符串数组
    @param source_charset string 源字符集
    @return table 转换后的数组
    @return table 转换报告 {success, failed, errors}
]]
function _M.convert_array_to_utf8(strings, source_charset)
    if not strings or type(strings) ~= "table" then
        return {}, {success = 0, failed = 0, errors = {}}
    end

    local results = {}
    local report = {success = 0, failed = 0, errors = {}}

    for i, str in ipairs(strings) do
        if type(str) == "string" and #str > 0 then
            local converted, err = _M.convert_to_utf8(str, source_charset)
            results[i] = converted
            if err then
                report.failed = report.failed + 1
                table.insert(report.errors, {index = i, error = err})
            else
                report.success = report.success + 1
            end
        else
            results[i] = str
        end
    end

    return results, report
end
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    检查字符集是否被支持
    Check if charset is supported
    @param charset string 字符集名称
    @return boolean 是否支持
]]
function _M.is_supported(charset)
    if not charset then
        return false
    end

    charset = charset:lower():gsub("%s+", "")

    for _, supported in ipairs(SUPPORTED_ENCODINGS) do
        if supported == charset then
            return true
        end
    end

    return false
end
--[[
    获取支持的字符集列表
    Get list of supported charsets
    @return table 字符集列表
]]
function _M.get_supported()
    local unique = {}
    for _, enc in ipairs(SUPPORTED_ENCODINGS) do
        local normalized = _M.normalize_charset(enc)
        unique[normalized] = true
    end

    local result = {}
    for charset in pairs(unique) do
        table.insert(result, charset)
    end
    table.sort(result)

    return result
end
--[[
    清理字符串 (移除无效字节)
    Clean string by removing invalid bytes
    @param data string 输入数据
    @param charset string 预期字符集
    @return string 清理后的数据
]]
function _M.clean_string(data, charset)
    if not data then
        return ""
    end

    charset = charset and _M.normalize_charset(charset) or "UTF-8"

    if charset == "UTF-8" or charset == "UTF8" then

        local is_valid = _M.validate_utf8(data)
        if is_valid then
            return data
        end

        -- 移除无效字节
        local cleaned = {}
        local i = 1
        local len = #data

        while i <= len do

            local b = string.byte(data, i)
            local valid = true

            if b < 0x80 then
                -- ASCII
                i = i + 1
            elseif b >= 0xC2 and b <= 0xDF and i + 1 <= len then
                local b2 = string.byte(data, i + 1)
                if b2 >= 0x80 and b2 <= 0xBF then
                    table.insert(cleaned, string.char(b, b2))
                    i = i + 2
                else
                    valid = false
                    i = i + 1
                end
            elseif b >= 0xE0 and b <= 0xEF and i + 2 <= len then
                local b2 = string.byte(data, i + 1)
                local b3 = string.byte(data, i + 2)
                if b2 >= 0x80 and b2 <= 0xBF and b3 >= 0x80 and b3 <= 0xBF then
                    table.insert(cleaned, string.char(b, b2, b3))
                    i = i + 3
                else
                    valid = false
                    i = i + 1
                end
            elseif b >= 0xF0 and b <= 0xF4 and i + 3 <= len then
                local b2 = string.byte(data, i + 1)
                local b3 = string.byte(data, i + 2)
                local b4 = string.byte(data, i + 3)
                if b2 >= 0x80 and b2 <= 0xBF and b3 >= 0x80 and b3 <= 0xBF and b4 >= 0x80 and b4 <= 0xBF then
                    table.insert(cleaned, string.char(b, b2, b3, b4))
                    i = i + 4
                else
                    valid = false
                    i = i + 1
                end
            else
                valid = false
                i = i + 1
            end

            if not valid then
                -- 替换为替换字符
                table.insert(cleaned, "?")
            end
        end

        return table.concat(cleaned)
    end

    return data
end
return _M
