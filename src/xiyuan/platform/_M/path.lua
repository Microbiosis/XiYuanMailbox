--[[
    xiyuan.platform._M.path
    跨平台路径操作工具

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}

-- ============================================================================
-- Platform Detection / 平台检测
-- ============================================================================
local IS_WINDOWS = package.config:sub(1, 1) == "\\"
local SEP = IS_WINDOWS and "\\" or "/"

-- ============================================================================
-- Path Constants / 路径常量
-- ============================================================================
_M.sep = SEP
_M.pathsep = IS_WINDOWS and ";" or ":"

-- ============================================================================
-- Path Normalization / 路径规范化
-- ============================================================================
--- 规范化路径（统一分隔符）
function _M.normalize(path)
    if not path then
        return nil
    end
    -- 替换反斜线为正斜线
    local normalized = path:gsub("\\", "/"):gsub("//+", "/")
    -- 移除尾部斜线（除非是根目录）
    normalized = normalized:gsub("/+$", "")
    return normalized
end

--- 转换为平台特定路径
function _M.platform_path(path)
    if not path then
        return nil
    end
    if IS_WINDOWS then
        return path:gsub("/", "\\")
    end
    return path
end

--- 转换为Unix风格路径
function _M.unix_path(path)
    if not path then
        return nil
    end
    return path:gsub("\\", "/")
end

-- ============================================================================
-- Path Components / 路径组件
-- ============================================================================
--- 获取目录部分
function _M.dirname(path)
    if not path then
        return nil
    end

    local normalized = _M.normalize(path)

    -- 查找最后一个斜杠
    local last_sep = normalized:match("^.*()/")
    if last_sep then
        local dir = normalized:sub(1, last_sep - 1)
        return dir == "" and "/" or dir
    end

    -- 没有目录部分
    return "."
end

--- 获取文件名部分
function _M.basename(path)
    if not path then
        return nil
    end

    local normalized = _M.normalize(path)
    return normalized:match("^.*/([^/]+)$") or normalized
end

--- 获取文件扩展名
function _M.extension(path)
    if not path then
        return nil
    end

    local filename = _M.basename(path)
    return filename:match("%.([^.]+)$") or ""
end

--- 获取不带扩展名的文件名
function _M.stem(path)
    if not path then
        return nil
    end

    local filename = _M.basename(path)
    return filename:match("^(.+)%.[^.]+$") or filename
end

-- ============================================================================
-- Path Joining / 路径拼接
-- ============================================================================
--- 拼接路径
function _M.join(...)
    local parts = {...}
    if #parts == 0 then
        return ""
    end

    local result = ""
    for _, part in ipairs(parts) do
        if part and part ~= "" then
            if result == "" then
                result = part
            else
                -- 确保上一个部分不以斜杠结尾
                result = result:gsub("/+$", ""):gsub("\\+$", "")
                -- 确保当前部分不以斜杠开头
                part = part:gsub("^/+", ""):gsub("^\\+", "")
                result = result .. SEP .. part
            end
        end
    end

    return _M.normalize(result)
end

--- 拼接多个路径
function _M.concat(...)
    return _M.join(...)
end

-- ============================================================================
-- Path Testing / 路径检测
-- ============================================================================
--- 检查路径是否绝对
function _M.is_absolute(path)
    if not path then
        return false
    end

    if IS_WINDOWS then
        -- Windows: 盘符或UNC路径
        return path:match("^[A-Za-z]:") ~= nil or path:match("^\\\\") ~= nil
    else
        -- Unix: 以斜杠开头
        return path:match("^/") ~= nil
    end
end

--- 检查路径是否相对
function _M.is_relative(path)
    return not _M.is_absolute(path)
end

-- ============================================================================
-- Path Resolution / 路径解析
-- ============================================================================
--- 解析相对路径为绝对路径
function _M.absolute(path, base)
    if not path then
        return nil
    end

    -- 如果是绝对路径，直接规范化
    if _M.is_absolute(path) then
        return _M.normalize(path)
    end

    -- 使用基准路径
    base = base or _M.current_dir()
    return _M.normalize(_M.join(base, path))
end

--- 获取当前目录
function _M.current_dir()
    if IS_WINDOWS then
        local handle = io.popen("cd")
        if handle then
            local cwd = handle:read("*a"):match("[^\r\n]+")
            handle:close()
            return cwd
        end
    else
        local handle = io.popen("pwd")
        if handle then
            local cwd = handle:read("*a"):match("[^\r\n]+")
            handle:close()
            return cwd
        end
    end
    return "."
end

-- ============================================================================
-- File Name Safe / 文件名安全处理
-- ============================================================================
--- 清理文件名（移除不安全字符）
function _M.sanitize_filename(filename)
    if not filename then
        return nil
    end

    -- 移除或替换不安全字符
    local sanitized = filename
        :gsub("[<>:\"|?*]", "_")  -- Windows不安全字符
        :gsub("[\\/]", SEP)         -- 统一分隔符
        :gsub("^%s+", "")          -- 移除前导空格
        :gsub("%s+$", "")          -- 移除尾部空格
        :gsub("^%.+", "_")         -- 避免以点开头

    -- 限制长度
    if #sanitized > 255 then
        local ext = _M.extension(sanitized)
        local stem = _M.stem(sanitized)
        sanitized = stem:sub(1, 255 - #ext - 1) .. "." .. ext
    end

    return sanitized
end

--- 生成安全路径
function _M.safe_path(path)
    if not path then
        return nil
    end

    local dir = _M.dirname(path)
    local filename = _M.basename(path)

    return _M.join(dir, _M.sanitize_filename(filename))
end

-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M
