--[[
    HTML Mail Processing Module
    HTML 邮件处理模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides HTML mail parsing and plain text conversion functionality
    提供 HTML 邮件解析和纯文本转换功能

    Author: Microbiosis (明微)
]]
local _M = {}
-- Charset detection module / 字符集检测模块
local charset = require("xiyuan.lib.utils.charset")
--[[
    HTML 转纯文本
    @param html string HTML 内容
    @return string 纯文本
]]
function _M.to_plain_text(html)
    if not html then
        return ""
    end

    local text = html

    -- 移除脚本和样式
    text = text:gsub("<script[^>]*>.-</script>", "")
    text = text:gsub("<style[^>]*>.-</style>", "")

    -- 转换标签为换行
    text = text:gsub("<br%s*/?>", "\n")
    text = text:gsub("<p%s*/?>", "\n\n")
    text = text:gsub("<div%s*/?>", "\n")
    text = text:gsub("<tr%s*/?>", "\n")

    -- 移除所有 HTML 标签
    text = text:gsub("<[^>]+>", "")

    -- 解码 HTML 实体
    text = _M.decode_entities(text)

    -- 规范化空白
    text = text:gsub("[ \t]+", " ")
    text = text:gsub("\n[ \t]+", "\n")
    text = text:gsub("[ \t]+\n", "\n")
    text = text:gsub("\n+", "\n")
    text = text:gsub("^\n+", "")
    text = text:gsub("\n+$", "")

    return text
end
--[[
    解码 HTML 实体
    @param text string 文本
    @return string 解码文本
]]
function _M.decode_entities(text)
    local entities = {
        ["&nbsp;"] = " ",
        ["&amp;"] = "&",
        ["&lt;"] = "<",
        ["&gt;"] = ">",
        ["&quot;"] = '"',
        ["&apos;"] = "'",
        ["&mdash;"] = "—",
        ["&ndash;"] = "–",
        ["&copy;"] = "©",
        ["&reg;"] = "®",
        ["&trade;"] = "™",
        ["&deg;"] = "°",
        ["&plusmn;"] = "±",
        ["&times;"] = "×",
        ["&divide;"] = "÷",
        ["&#160;"] = " ",
        ["&#39;"] = "'",
        ["&#x27;"] = "'",
        ["&#x2F;"] = "/"
    }

    for entity, char in pairs(entities) do
        text = text:gsub(entity, char)
    end

    -- 解码数字实体
    text = text:gsub("&#(%d+);", function(num)
        return string.char(tonumber(num))
    end)

    text = text:gsub("&#x([%x]+);", function(hex)
        return string.char(tonumber(hex, 16))
    end)

    return text
end
--[[
    提取 HTML 中的图片
    @param html string HTML 内容
    @return table 图片列表 [{src, alt, cid}]
]]
function _M.extract_images(html)
    local images = {}

    -- 提取 img 标签
    for src, alt in html:gmatch('<img[^>]+src="([^"]+)"[^>]*(?:alt="([^"]*)")?[^>]*>') do
        table.insert(images, {
            src = src,
            alt = alt or "",
            cid = nil
        })
    end

    for src, alt in html:gmatch('<img[^>]*(?:alt="([^"]*)")?[^>]+src="([^"]+)"[^>]*>') do
        -- 检查是否已存在
        local found = false
        for _, img in ipairs(images) do
            if img.src == src then
                found = true
                break
            end
        end
        if not found then
            table.insert(images, {
                src = src,
                alt = alt or "",
                cid = nil
            })
        end
    end

    return images
end
--[[
    提取 HTML 中的链接
    @param html string HTML 内容
    @return table 链接列表 [{href, text}]
]]
function _M.extract_links(html)
    local links = {}

    for href, text in html:gmatch('<a[^>]+href="([^"]+)"[^>]*>([^<]*)</a>') do
        table.insert(links, {
            href = href,
            text = _M.decode_entities(text)
        })
    end

    return links
end
--[[
    清理 HTML (移除危险内容)
    @param html string HTML 内容
    @return string 清理后的 HTML
]]
function _M.sanitize(html)
    if not html then
        return ""
    end

    local clean = html

    -- 移除脚本
    clean = clean:gsub("<script[^>]*>.-</script>", "")
    clean = clean:gsub("<script[^>]*/?>", "")

    -- 移除内联脚本
    clean = clean:gsub("on%s*%w+%s*%=", "")

    -- 移除样式 (可选，保留样式更安全)
    -- clean = clean:gsub("<style[^>]*>.-</style>", "")

    -- 移除 iframe
    clean = clean:gsub("<iframe[^>]*>.-</iframe>", "")
    clean = clean:gsub("<iframe[^>]*/?>", "")

    -- 移除对象
    clean = clean:gsub("<object[^>]*>.-</object>", "")
    clean = clean:gsub("<embed[^>]*>", "")

    -- 移除表单
    clean = clean:gsub("<form[^>]*>.-</form>", "")
    clean = clean:gsub("<input[^>]*/?>", "")

    -- 移除危险属性
    clean = clean:gsub("javascript%s*:%s*", "")
    clean = clean:gsub("on%s*%w+%s*=%s*\"[^\"]*\"", "")
    clean = clean:gsub("on%s*%w+%s*=%s*'[^']*'", "")

    return clean
end
--[[
    提取纯文本中的 URLs
    @param text string 文本
    @return table URL 列表
]]
function _M.extract_urls(text)
    local urls = {}

    -- URL 正则
    local url_pattern = "https?://[%w%-%.%_%~/:?#%[%]@!$&'()*+,;=%#]+"

    for url in text:gmatch(url_pattern) do
        table.insert(urls, url)
    end

    return urls
end
--[[
    修复 HTML 中的相对路径
    @param html string HTML 内容
    @param base_url string 基础 URL
    @return string 修复后的 HTML
]]
function _M.fix_relative_urls(html, base_url)
    -- 解析基础 URL
    local protocol, host = base_url:match("^(https?)://([^/]+)")

    if not protocol or not host then
        return html
    end

    -- 修复 src
    html = html:gsub('src="(//[^"]+)"', 'src="' .. protocol .. ':%1"')
    html = html:gsub('src="(/[^"]+)"', 'src="' .. protocol .. '://' .. host .. '%1"')

    -- 修复 href
    html = html:gsub('href="(//[^"]+)"', 'href="' .. protocol .. ':%1"')
    html = html:gsub('href="(/[^"]+)"', 'href="' .. protocol .. '://' .. host .. '%1"')

    return html
end
--[[
    获取 HTML 的头部信息
    @param html string HTML 内容
    @return table 头部信息
]]
function _M.get_meta_info(html)
    local info = {
        title = "",
        description = "",
        charset = "UTF-8",
        viewport = ""
    }

    -- 标题
    info.title = html:match("<title%s*>([^<]+)</title>")

    -- 描述
    local desc_pattern = '<meta[^>]+name%s*=%s*"description"[^>]+content%s*=%s*"([^"]+)"'
    info.description = html:match(desc_pattern)

    if not info.description then
        info.description = html:match("name%s*=%s*\"description\"%s*content%s*=%s*\"([^\"]+)\"")
    end

    -- 字符集检测 (使用charset模块进行智能检测)
    -- Charset detection using charset module for intelligent detection
    local detected_charset = charset.extract_from_meta(html)
    if detected_charset then
        info.charset = charset.normalize_charset(detected_charset)
    else
        -- 尝试统计方法检测编码
        local stat_charset, confidence = charset.detect_charset(html)
        if confidence > 0.5 then
            info.charset = stat_charset
        else
            info.charset = "UTF-8"
        end
    end

    -- Viewport
    info.viewport = html:match('<meta[^>]+name%s*=%s*"viewport"[^>]+content%s*=%s*"([^"]+)"') or ""

    return info
end
--[[
    创建内嵌图片的 HTML (CID 替换)
    @param html string HTML 内容
    @param cid_to_content table CID 到内容的映射
    @return string 替换后的 HTML
]]
function _M.inline_images(html, cid_to_content)
    local mime = require("xiyuan.lib.protocol.mime")

    for cid, content in pairs(cid_to_content) do
        local cid_tag = "cid:" .. cid
        local base64_data = mime.base64_encode(content)

        -- 简单替换，实际需要更复杂的 MIME 处理
        html = html:gsub('src%s*=%s*["\']?' .. cid_tag .. '["\']?',
            'src="data:image/png;base64,' .. base64_data .. '"')
    end

    return html
end
--[[
    统计文本长度
    @param text string 文本
    @return number 字符数
]]
function _M.count_chars(text)
    if not text then
        return 0
    end

    -- 移除 HTML 标签
    local clean = text:gsub("<[^>]+>", "")
    return #clean
end
--[[
    截断文本到指定长度
    @param text string 文本
    @param max_length number 最大长度
    @param suffix string 后缀
    @return string 截断后的文本
]]
function _M.truncate(text, max_length, suffix)
    suffix = suffix or "..."

    if not text or #text <= max_length then
        return text
    end

    -- 移除 HTML 标签
    local clean = text:gsub("<[^>]+>", "")

    if #clean <= max_length then
        return text:sub(1, max_length) .. suffix
    end

    -- 找到合适的截断点
    local truncated = clean:sub(1, max_length - #suffix)

    -- 避免截断单词
    local last_space = truncated:match(".*()%s")
    if last_space and last_space > max_length * 0.8 then
        truncated = truncated:sub(1, last_space)
    end

    return truncated .. suffix
end
return _M
