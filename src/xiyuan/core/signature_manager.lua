--[[
    Signature Manager Module - Multi-Signature Management
    签名管理模块 - 多签名档管理
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides multi-signature management including HTML/plain text signatures,
    automatic signature selection based on sender account, signature preview,
    and template variable support.
    提供多签名档管理，包括HTML/纯文本签名、按发件账户自动选择签名、
    签名预览和模板变量支持。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local ok, error_codes = pcall(require, "xiyuan.core.error_codes")
if not ok or not error_codes then
    error_codes = {
        new = function(code, msg, ctx)
            return {code = code, message = msg or code, context = ctx or {}}
        end
    }
end
local _, logger = pcall(require, "xiyuan.core.logger")
if not _ then
    logger = {
        debug = function() end,
        info = function() end,
        warn = function() end,
        error = function() end
    }
end
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- Signature types / 签名类型
local SignatureType = {
    PLAIN = "plain",               -- Plain text / 纯文本
    HTML = "html",                 -- HTML format / HTML格式
    MULTIPART = "multipart"        -- Multi-part (both) / 多部分（两者都有）
}
-- Signature scope / 签名适用范围
local SignatureScope = {
    GLOBAL = "global",             -- Available to all accounts / 对所有账户可用
    PERSONAL = "personal",         -- Personal use only / 仅个人使用
    BUSINESS = "business"          -- Business use / 商务使用
}
-- Variable patterns / 变量模式
local VAR_PATTERN = "{{([^}]+)}}"
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis",
    -- Export enums / 导出枚举
    SignatureType = SignatureType,
    SignatureScope = SignatureScope
}
-- Default configuration / 默认配置
local default_config = {
    -- Storage path for signatures / 签名存储路径
    storage_path = "./data/signatures",
    -- Maximum signature size in bytes / 最大签名大小（字节）
    max_signature_size = 10240,
    -- Maximum number of signatures / 最大签名数量
    max_signatures = 50,
    -- Default signature ID / 默认签名ID
    default_signature_id = nil,
    -- Enable automatic signature selection / 启用自动签名选择
    auto_select_enabled = true,
    -- Signature selection rules / 签名选择规则
    selection_rules = {
        by_domain = true,          -- Select by email domain / 按域名选择
        by_account = true          -- Select by account / 按账户选择
    }
}
-- Current configuration / 当前配置
local config = {}
-- ============================================================================
-- Internal State / 内部状态
-- ============================================================================
-- Signature storage / 签名存储
local signature_storage = {}
-- Signature usage history / 签名使用历史
local usage_history = {}
-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================
--[[
    Generate unique signature ID
    生成唯一签名ID
    @return string unique ID
]]
local function generate_id()
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    return string.format("sig_%d_%d", timestamp, random)
end
--[[
    Deep copy a table
    深拷贝表
    @param orig table original table
    @return table copied table
]]
local function deep_copy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in next, orig, nil do
            copy[deep_copy(orig_key)] = deep_copy(orig_value)
        end
        setmetatable(copy, deep_copy(getmetatable(orig)))
    else
        copy = orig
    end
    return copy
end
--[[
    Sanitize and validate signature ID
    清理并验证签名ID
    @param id string signature ID
    @return string sanitized ID or nil
]]
local function sanitize_id(id)
    if type(id) ~= "string" then
        return nil
    end
    return id:gsub("[^%w%-_]", ""):sub(1, 64)
end
--[[
    Validate signature data
    验证签名数据
    @param signature table signature data
    @return boolean, string is valid, error message
]]
local function validate_signature(signature)
    if type(signature) ~= "table" then
        return false, "Signature must be a table"
    end

    if not signature.name or type(signature.name) ~= "string" then
        return false, "Signature name is required"
    end

    if #signature.name > 100 then
        return false, "Signature name too long (max 100 characters)"
    end

    -- Check content / 检查内容
    local has_content = signature.plain or signature.html or signature.content
    if not has_content then
        return false, "At least one signature content (plain/html) is required"
    end

    local plain_size = #(signature.plain or signature.content or "")
    local html_size = #(signature.html or "")

    if plain_size + html_size > config.max_signature_size then
        return false, string.format("Signature content exceeds maximum size of %d bytes", config.max_signature_size)
    end

    return true, nil
end
--[[
    Extract variables from signature content
    从签名内容中提取变量
    @param content string signature content
    @return table list of variable names
]]
local function extract_variables(content)
    if type(content) ~= "string" then
        return {}
    end

    local variables = {}
    local var_map = {}

    for var_name in content:gmatch(VAR_PATTERN) do
        local trimmed = var_name:gsub("^%s+", ""):gsub("%s+$", "")
        if not var_map[trimmed] then
            var_map[trimmed] = true
            table.insert(variables, trimmed)
        end
    end

    return variables
end
--[[
    HTML escape for plain text to HTML conversion
    HTML转义用于纯文本转HTML
    @param str string string to escape
    @return string escaped string
]]
local function html_escape(str)
    if type(str) ~= "string" then
        return ""
    end
    return str
        :gsub("&", "&amp;")
        :gsub("<", "&lt;")
        :gsub(">", "&gt;")
        :gsub('"', "&quot;")
        :gsub("'", "&#39;")
end
--[[
    Convert plain text to HTML
    将纯文本转换为HTML
    @param plain_text string plain text
    @return string HTML formatted text
]]
local function plain_to_html(plain_text)
    if type(plain_text) ~= "string" then
        return ""
    end

    -- Escape HTML first / 首先转义HTML
    local html = html_escape(plain_text)

    -- Convert line breaks / 转换换行符
    html = html:gsub("\r\n", "<br/>")
    html = html:gsub("\n", "<br/>")
    html = html:gsub("\r", "<br/>")

    -- Convert multiple spaces / 转换多个空格
    html = html:gsub("  ", "&nbsp; ")

    return html
end
-- ============================================================================
-- Signature CRUD Operations / 签名增删改查操作
-- ============================================================================
--[[
    Initialize the signature module
    初始化签名模块
    @param user_config table user configuration
    @return boolean success
]]
function _M.init(user_config)
    deep_copy(default_config)
    if user_config and type(user_config) == "table" then
        for k, v in pairs(user_config) do
            if type(v) == "table" then
                config[k] = deep_copy(v)
            else
                config[k] = v
            end
        end
    end

    -- Initialize storage / 初始化存储
    signature_storage = {}
    usage_history = {}

    -- Create default signatures / 创建默认签名
    _M.create({
        name = "Default",
        name_zh = "默认签名",
        plain = "Best regards,\n{{user_name}}\n{{user_title}}\n{{company_name}}",
        type = SignatureType.PLAIN,
        scope = SignatureScope.GLOBAL,
        is_default = true,
        variables = {"user_name", "user_title", "company_name"}
    })

    _M.create({
        name = "Formal",
        name_zh = "正式签名",
        plain = "Sincerely,\n{{user_name}}\n{{user_title}}\n{{company_name}}\nPhone: {{phone}}\nEmail: {{email}}",
        html = "<p>Sincerely,<br/>" ..
            "{{user_name}}<br/>" ..
            "{{user_title}}<br/>" ..
            "{{company_name}}<br/>" ..
            "Phone: {{phone}}<br/>" ..
            "Email: <a href='mailto:{{email}}'>{{email}}</a></p>",
        type = SignatureType.MULTIPART,
        scope = SignatureScope.BUSINESS,
        variables = {"user_name", "user_title", "company_name", "phone", "email"}
    })

    _M.create({
        name = "Casual",
        name_zh = "休闲签名",
        plain = "Cheers,\n{{user_name}}",
        type = SignatureType.PLAIN,
        scope = SignatureScope.PERSONAL,
        variables = {"user_name"}
    })

    logger.info("Signature manager module initialized")
    return true
end
--[[
    Create a new signature
    创建新签名
    @param signature_data table signature data
    @return string, table signature ID, error
]]
function _M.create(signature_data)
    local signature = deep_copy(signature_data)

    -- Validate / 验证
    local is_valid, err = validate_signature(signature)
    if not is_valid then
        return nil, error_codes.new("SIG_001", err, {signature_name = signature.name})
    end

    -- Check max signatures limit / 检查最大签名数限制
    local count = 0
    for _ in pairs(signature_storage) do
        count = count + 1
    end
    if count >= config.max_signatures then
        return nil, error_codes.new("SIG_002", "Maximum signature limit reached", {limit = config.max_signatures})
    end

    -- Generate ID / 生成ID
    if not signature.id then
        signature.id = generate_id()
    else
        signature.id = sanitize_id(signature.id)
    end

    -- Ensure unique ID / 确保ID唯一
    while signature_storage[signature.id] do
        signature.id = generate_id()
    end

    -- Normalize type / 标准化类型
    if signature.plain and signature.html then
        signature.type = SignatureType.MULTIPART
    elseif signature.html then
        signature.type = SignatureType.HTML
    else
        signature.type = SignatureType.PLAIN
    end

    -- Extract variables / 提取变量
    local plain_content = signature.plain or signature.content or ""
    local html_content = signature.html or ""
    signature.variables = extract_variables(plain_content .. html_content)

    -- Set metadata / 设置元数据
    signature.created_at = os.time()
    signature.updated_at = os.time()
    signature.use_count = 0

    -- Handle default flag / 处理默认标志
    if signature.is_default then
        for _, sig in pairs(signature_storage) do
            sig.is_default = false
        end
        config.default_signature_id = signature.id
    end

    -- Normalize content / 标准化内容
    signature.content = signature.plain

    -- Store / 存储
    signature_storage[signature.id] = signature

    logger.info(string.format("Signature created: %s (%s)", signature.id, signature.name))
    return signature.id, nil
end
--[[
    Get signature by ID
    通过ID获取签名
    @param signature_id string signature ID
    @return table, nil signature data or nil
]]
function _M.get(signature_id)
    local signature = signature_storage[signature_id]
    if signature then
        -- Increment usage / 增加使用计数
        signature.use_count = (signature.use_count or 0) + 1

        -- Record usage / 记录使用
        table.insert(usage_history, {
            signature_id = signature_id,
            timestamp = os.time()
        })

        -- Trim history / 修剪历史
        while #usage_history > 1000 do
            table.remove(usage_history, 1)
        end
    end
    return signature
end
--[[
    Update signature
    更新签名
    @param signature_id string signature ID
    @param updates table fields to update
    @return boolean, table success, error
]]
function _M.update(signature_id, updates)
    local signature = signature_storage[signature_id]
    if not signature then
        return false, error_codes.new("SIG_003", "Signature not found", {signature_id = signature_id})
    end

    -- Apply updates / 应用更新
    for key, value in pairs(updates) do
        if key ~= "id" and key ~= "created_at" then
            signature[key] = value
        end
    end

    -- Re-extract variables if content changed / 如果内容改变则重新提取变量
    if updates.plain or updates.html then
        local plain_content = signature.plain or signature.content or ""
        local html_content = signature.html or ""
        signature.variables = extract_variables(plain_content .. html_content)

        -- Re-normalize type / 重新标准化类型
        if signature.plain and signature.html then
            signature.type = SignatureType.MULTIPART
        elseif signature.html then
            signature.type = SignatureType.HTML
        else
            signature.type = SignatureType.PLAIN
        end
    end

    -- Handle default flag change / 处理默认标志变化
    if updates.is_default == true then
        for id, sig in pairs(signature_storage) do
            sig.is_default = (id == signature_id)
        end
        config.default_signature_id = signature_id
    elseif updates.is_default == false and signature.is_default then
        signature.is_default = false
        config.default_signature_id = nil
    end

    -- Normalize content / 标准化内容
    signature.content = signature.plain

    signature.updated_at = os.time()

    logger.info(string.format("Signature updated: %s", signature_id))
    return true, nil
end
--[[
    Delete signature
    删除签名
    @param signature_id string signature ID
    @return boolean, table success, error
]]
function _M.delete(signature_id)
    local signature = signature_storage[signature_id]
    if not signature then
        return false, error_codes.new("SIG_003", "Signature not found", {signature_id = signature_id})
    end

    -- Check if default / 检查是否是默认
    if signature.is_default then
        config.default_signature_id = nil
    end

    signature_storage[signature_id] = nil

    logger.info(string.format("Signature deleted: %s", signature_id))
    return true, nil
end
-- ============================================================================
-- Signature Listing / 签名列表
-- ============================================================================
--[[
    List all signatures
    列出所有签名
    @param filters table optional filters
    @return table list of signatures
]]
function _M.list(filters)
    filters = filters or {}
    local results = {}

    for _, signature in pairs(signature_storage) do
        local match = true

        -- Filter by type / 按类型过滤
        if filters.type then
            match = match and signature.type == filters.type
        end

        -- Filter by scope / 按范围过滤
        if filters.scope then
            match = match and signature.scope == filters.scope
        end

        -- Filter by default / 按默认过滤
        if filters.is_default ~= nil then
            match = match and signature.is_default == filters.is_default
        end

        if match then
            table.insert(results, signature)
        end
    end

    -- Sort by name / 按名称排序
    table.sort(results, function(a, b)
        return a.name < b.name
    end)

    return results
end
-- ============================================================================
-- Signature Selection / 签名选择
-- ============================================================================
--[[
    Select appropriate signature based on context
    根据上下文选择合适的签名
    @param context table selection context (account, domain, preferences)
    @return table selected signature
]]
function _M.select_signature(context)
    context = context or {}

    if not config.auto_select_enabled then
        -- Return default if auto-select disabled / 如果禁用自动选择则返回默认
        if config.default_signature_id then
            return signature_storage[config.default_signature_id]
        end
        return nil
    end

    local selected = nil
    local score = 0

    for _, signature in pairs(signature_storage) do
        local sig_score = 0

        -- Score based on account match / 按账户匹配评分
        if context.account_id and signature.account_id == context.account_id then
            sig_score = sig_score + 100
        end

        -- Score based on domain match / 按域名匹配评分
        if context.domain and signature.domains then
            for _, domain in ipairs(signature.domains) do
                if domain == context.domain then
                    sig_score = sig_score + 50
                    break
                end
            end
        end

        -- Score based on scope / 按范围评分
        if context.scope then
            if signature.scope == context.scope then
                sig_score = sig_score + 20
            elseif signature.scope == SignatureScope.GLOBAL then
                sig_score = sig_score + 10
            end
        end

        -- Score based on default flag / 按默认标志评分
        if signature.is_default then
            sig_score = sig_score + 5
        end

        -- Prefer higher usage / 优先使用频率高的
        sig_score = sig_score + (signature.use_count or 0) * 0.01

        if sig_score > score then
            score = sig_score
            selected = signature
        end
    end

    return selected
end
--[[
    Get default signature
    获取默认签名
    @return table default signature
]]
function _M.get_default()
    if config.default_signature_id then
        return signature_storage[config.default_signature_id]
    end

    -- Fallback to first signature / 回退到第一个签名
    local first_key = next(signature_storage)
    if first_key then
        return signature_storage[first_key]
    end

    return nil
end
--[[
    Set default signature
    设置默认签名
    @param signature_id string signature ID
    @return boolean, table success, error
]]
function _M.set_default(signature_id)
    local signature = signature_storage[signature_id]
    if not signature then
        return false, error_codes.new("SIG_003", "Signature not found", {signature_id = signature_id})
    end

    -- Clear existing defaults / 清除现有默认
    for _, sig in pairs(signature_storage) do
        sig.is_default = false
    end

    -- Set new default / 设置新默认
    signature.is_default = true
    config.default_signature_id = signature_id

    logger.info(string.format("Default signature set: %s", signature_id))
    return true, nil
end
-- ============================================================================
-- Signature Rendering / 签名渲染
-- ============================================================================
--[[
    Substitute variables in signature
    替换签名中的变量
    @param signature table signature
    @param variables table variable values
    @return table rendered signature
]]
function _M.substitute(signature, variables)
    if not signature then
        return nil
    end

    variables = variables or {}

    local function do_substitute(str)
        if type(str) ~= "string" then
            return str
        end
        return str:gsub(VAR_PATTERN, function(match)
            local var_name = match:sub(3, -3):gsub("^%s+", ""):gsub("%s+$", "")
            local value = variables[var_name]
            if value ~= nil then
                return tostring(value)
            end
            return match  -- Keep original / 保留原样
        end)
    end

    return {
        plain = do_substitute(signature.plain or signature.content),
        html = do_substitute(signature.html),
        type = signature.type
    }
end
--[[
    Get signature for email format
    获取适合邮件格式的签名
    @param signature_id string signature ID
    @param variables table variable values
    @param prefer_html boolean prefer HTML format
    @return string rendered signature content
]]
function _M.get_for_email(signature_id, variables, prefer_html)
    local signature = signature_id and signature_storage[signature_id] or _M.select_signature(variables)

    if not signature then
        return ""
    end

    -- Substitute variables / 替换变量
    local rendered = _M.substitute(signature, variables)

    -- Return appropriate format / 返回适当的格式
    if prefer_html then
        if rendered.html then
            return rendered.html
        elseif rendered.plain then
            return plain_to_html(rendered.plain)
        end
    else
        if rendered.plain then
            return rendered.plain
        end
    end

    return rendered.plain or rendered.html or ""
end
-- ============================================================================
-- Signature Preview / 签名预览
-- ============================================================================
--[[
    Generate signature preview
    生成签名预览
    @param signature_id string signature ID
    @param sample_data table sample variable values
    @return table preview result
]]
function _M.preview(signature_id, sample_data)
    local signature = signature_storage[signature_id]
    if not signature then
        return nil, error_codes.new("SIG_003", "Signature not found", {signature_id = signature_id})
    end

    -- Generate sample data / 生成示例数据
    sample_data = sample_data or {}
    for _, var_name in ipairs(signature.variables or {}) do
        if not sample_data[var_name] then
            sample_data[var_name] = "[" .. var_name .. "]"
        end
    end

    -- Render signature / 渲染签名
    local rendered = _M.substitute(signature, sample_data)

    return {
        signature_id = signature_id,
        signature_name = signature.name,
        plain = rendered.plain,
        html = rendered.html,
        type = signature.type,
        variables = signature.variables,
        sample_data = sample_data
    }
end
-- ============================================================================
-- Signature Assignment / 签名分配
-- ============================================================================
--[[
    Assign signature to account
    为账户分配签名
    @param signature_id string signature ID
    @param account_id string account ID
    @return boolean, table success, error
]]
function _M.assign_to_account(signature_id, account_id)
    local signature = signature_storage[signature_id]
    if not signature then
        return false, error_codes.new("SIG_003", "Signature not found", {signature_id = signature_id})
    end

    signature.account_id = account_id
    signature.updated_at = os.time()

    logger.info(string.format("Signature %s assigned to account %s", signature_id, account_id))
    return true, nil
end
--[[
    Assign signature to domains
    为域名分配签名
    @param signature_id string signature ID
    @param domains table list of domains
    @return boolean, table success, error
]]
function _M.assign_to_domains(signature_id, domains)
    local signature = signature_storage[signature_id]
    if not signature then
        return false, error_codes.new("SIG_003", "Signature not found", {signature_id = signature_id})
    end

    signature.domains = domains
    signature.updated_at = os.time()

    logger.info(string.format("Signature %s assigned to domains: %s", signature_id, table.concat(domains, ", ")))
    return true, nil
end
--[[
    Get signatures for account
    获取账户的签名
    @param account_id string account ID
    @return table list of signatures
]]
function _M.get_for_account(account_id)
    local results = {}

    for _, signature in pairs(signature_storage) do
        if signature.account_id == account_id or signature.scope == SignatureScope.GLOBAL then
            table.insert(results, signature)
        end
    end

    return results
end
-- ============================================================================
-- Statistics / 统计
-- ============================================================================
--[[
    Get signature usage statistics
    获取签名使用统计
    @return table usage statistics
]]
function _M.get_statistics()
    local stats = {
        total_signatures = 0,
        by_type = {},
        by_scope = {},
        total_usage = 0,
        most_used = {},
        recent_usage = {}
    }

    local usage_count = {}

    for id, signature in pairs(signature_storage) do
        stats.total_signatures = stats.total_signatures + 1

        -- Count by type / 按类型统计
        local sig_type = signature.type or SignatureType.PLAIN
        stats.by_type[sig_type] = (stats.by_type[sig_type] or 0) + 1

        -- Count by scope / 按范围统计
        local scope = signature.scope or SignatureScope.GLOBAL
        stats.by_scope[scope] = (stats.by_scope[scope] or 0) + 1

        -- Total usage / 总使用量
        stats.total_usage = stats.total_usage + (signature.use_count or 0)

        usage_count[id] = {
            id = id,
            name = signature.name,
            use_count = signature.use_count or 0
        }
    end

    -- Sort by usage / 按使用量排序
    table.sort(usage_count, function(a, b) return a.use_count > b.use_count end)

    for i = 1, math.min(10, #usage_count) do
        table.insert(stats.most_used, usage_count[i])
    end

    -- Recent usage / 最近使用
    local recent = {}
    local seen = {}
    for i = #usage_history, 1, -1 do
        local entry = usage_history[i]
        if not seen[entry.signature_id] then
            seen[entry.signature_id] = true
            local sig = signature_storage[entry.signature_id]
            local sig_name = sig and sig.name or "Unknown"
            table.insert(recent, {
                signature_id = entry.signature_id,
                signature_name = sig_name,
                timestamp = entry.timestamp
            })
            if #recent >= 10 then
                break
            end
        end
    end
    stats.recent_usage = recent

    return stats
end
-- ============================================================================
-- Import/Export / 导入导出
-- ============================================================================
--[[
    Export signatures
    导出签名
    @param signature_ids table list of IDs to export (nil for all)
    @return table exported data
]]
function _M.export_signatures(signature_ids)
    local export_data = {
        version = _M._VERSION,
        exported_at = os.time(),
        signatures = {}
    }

    local ids_to_export = signature_ids

    if not ids_to_export then
        ids_to_export = {}
        for id in pairs(signature_storage) do
            table.insert(ids_to_export, id)
        end
    end

    for _, id in ipairs(ids_to_export) do
        local signature = signature_storage[id]
        if signature then
            table.insert(export_data.signatures, deep_copy(signature))
        end
    end

    return export_data
end
--[[
    Import signatures
    导入签名
    @param import_data table data to import
    @param options table import options
    @return table import results
]]
function _M.import_signatures(import_data, options)
    options = options or {}
    local results = {
        success_count = 0,
        error_count = 0,
        errors = {},
        imported_ids = {}
    }

    if type(import_data) ~= "table" or type(import_data.signatures) ~= "table" then
        results.error_count = 1
        results.errors[#results.errors + 1] = "Invalid import data format"
        return results
    end

    for _, signature in ipairs(import_data.signatures) do
        local is_valid, err = validate_signature(signature)
        if not is_valid then
            results.error_count = results.error_count + 1
            results.errors[#results.errors + 1] = {
                name = signature.name,
                error = err
            }
        else
            -- Handle ID conflict / 处理ID冲突
            if signature_storage[signature.id] and not options.overwrite then
                signature.id = nil
            end

            local new_id, create_err = _M.create(signature)
            if new_id then
                results.success_count = results.success_count + 1
                table.insert(results.imported_ids, new_id)
            else
                results.error_count = results.error_count + 1
                results.errors[#results.errors + 1] = {
                    name = signature.name,
                    error = create_err and create_err.message or "Unknown error"
                }
            end
        end
    end

    logger.info(string.format("Imported %d signatures, %d errors", results.success_count, results.error_count))
    return results
end
-- ============================================================================
-- Module Registration / 模块注册
-- ============================================================================
--[[
    Get module info
    获取模块信息
    @return table module information
]]
function _M.get_info()
    return {
        name = "Signature Manager Module",
        name_zh = "签名管理模块",
        version = _M._VERSION,
        author = _M._AUTHOR,
        total_signatures = 0
    }
end
return _M
