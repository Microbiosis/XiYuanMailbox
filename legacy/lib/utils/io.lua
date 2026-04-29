--[[
    IO Utilities / 文件操作工具

    纯 Lua 实现，无 shell 命令 fallback

    Author: Microbiosis (明微)
]]

local _M = {}

local sep = package.config:sub(1,1)

--============================================================================
-- 路径操作
--============================================================================

-- 拼接路径（跨平台）
function _M.join_path(...)
    return table.concat({...}, sep)
end

-- 规范化路径分隔符
function _M.normalize_path(path)
    return (path or ""):gsub("\\", "/"):gsub("/+", "/")
end

-- 规范化 package.path（转换为正斜杠）
function _M.normalize_package_path(...)
    local parts = {...}
    local result = {}
    for idx, part in ipairs(parts) do
        local np = _M.normalize_path(part)
        table.insert(result, np)
    end
    return table.concat(result, ";")
end

--============================================================================
-- 文件操作
--============================================================================

-- 读取文件内容
function _M.read_file(path)
    if not path then return nil end
    local f, _ = io.open(path, "r")
    if not f then return nil end
    local content = f:read("*a")
    f:close()
    if not content then return nil end
    return content:gsub("%s+$", "")
end

-- 写入文件内容
function _M.write_file(path, content)
    if not path or content == nil then return false end
    local f, _ = io.open(path, "w")
    if not f then return false end
    local ok, _ = f:write(content)
    if not ok then
        f:close()
        return false
    end
    local close_ok, _ = f:close()
    return close_ok ~= nil
end

-- 检查文件是否存在
function _M.file_exists(path)
    if not path then return false end
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

-- 获取文件大小
function _M.file_size(path)
    if not path then return nil end
    local f = io.open(path, "rb")
    if not f then return nil end
    local size = f:seek("end")
    f:close()
    return size
end

-- 复制文件
function _M.copy_file(src, dst)
    local content = _M.read_file(src)
    if not content then return false end
    return _M.write_file(dst, content)
end

--============================================================================
-- 目录操作 (纯 Lua)
--============================================================================

-- 确保目录存在
function _M.ensure_dir(path)
    if _M.file_exists(path) then return true end

    -- 移除末尾分隔符
    path = path:gsub("[" .. sep .. "/]+$", "")

    -- 分割路径
    local parts = {}
    for part in path:gmatch("[^" .. sep .. "]+") do
        table.insert(parts, part)
    end

    local current = ""
    for i, part in ipairs(parts) do
        if i > 1 or path:sub(1, 1) == sep then
            current = current .. sep
        end
        current = current .. part

        if current ~= "" and current ~= "." then
            if not _M.file_exists(current) then
                -- 使用 Lua 直接创建（通过写入一个临时文件再删除）
                local test_file = current .. sep .. ".dir_create_marker"
                local f = io.open(test_file, "w")
                if f then
                    f:close()
                    os.remove(test_file)
                end
            end
        end
    end

    return _M.file_exists(path)
end

--============================================================================
-- 模块加载
--============================================================================

-- 检查 Lua 模块是否可用
function _M.check_module(name)
    if not name then return false end
    return pcall(require, name)
end

--[[
    安全加载模块（简化实现）
    @param module_name string 模块名称
    @param optional boolean 是否为可选模块（不显示错误）
    @return module, error 返回 (模块或nil, 错误信息或nil)
]]
function _M.safe_require(module_name, optional)
    if not module_name then
        return nil, "模块名称不能为空"
    end

    local ok, result = pcall(require, module_name)

    if ok then
        return result, nil
    else
        if optional then
            -- 可选模块，静默失败
            return nil, nil
        else
            -- 必需模块，明确报错
            return nil, "【模块加载失败】" .. module_name .. "\n错误: " .. tostring(result)
        end
    end
end

return _M
