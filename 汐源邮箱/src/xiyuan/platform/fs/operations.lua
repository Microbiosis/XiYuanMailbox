--[[
    文件操作封装
    提供高级文件操作功能

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local fs = require("xiyuan.platform.fs")
local path_utils = require("xiyuan.platform.utils.path")
local _M = {}
--[[
    批量复制文件
    @param files table 文件映射 {src -> dst}
    @param callback function 进度回调 (completed, total)
    @return boolean, err
]]
function _M.batch_copy(files, callback)
    local total = #files
    local completed = 0

    for src, dst in pairs(files) do
        local ok, err = fs.copy(src, dst)
        if not ok then
            return false, string.format("复制失败 %s -> %s: %s", src, dst, err)
        end
        completed = completed + 1
        if callback then
            callback(completed, total)
        end
    end

    return true, nil
end
--[[
    批量移动文件
    @param files table 文件映射 {src -> dst}
    @param callback function 进度回调
    @return boolean, err
]]
function _M.batch_move(files, callback)
    local total = #files
    local completed = 0

    for src, dst in pairs(files) do
        local ok, err = fs.move(src, dst)
        if not ok then
            return false, string.format("移动失败 %s -> %s: %s", src, dst, err)
        end
        completed = completed + 1
        if callback then
            callback(completed, total)
        end
    end

    return true, nil
end
--[[
    批量删除文件
    @param files table 文件路径列表
    @param callback function 进度回调
    @return boolean, err
]]
function _M.batch_delete(files, callback)
    local total = #files
    local completed = 0
    local errors = {}

    for _, path in ipairs(files) do
        local ok, err = fs.remove(path)
        if not ok then
            table.insert(errors, string.format("%s: %s", path, err))
        end
        completed = completed + 1
        if callback then
            callback(completed, total)
        end
    end

    if #errors > 0 then
        return false, table.concat(errors, "\n")
    end

    return true, nil
end
--[[
    读取文件为行列表
    @param path string 文件路径
    @return table|nil, err
]]
function _M.read_lines(path)
    local content, err = fs.read(path)
    if not content then
        return nil, err
    end

    local lines = {}
    for line in content:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end

    return lines, nil
end
--[[
    写入行列表到文件
    @param path string 文件路径
    @param lines table 行列表
    @param append boolean 是否追加模式
    @return boolean, err
]]
function _M.write_lines(path, lines, append)
    local mode = append and "a" or "w"
    local file, err = io.open(path, mode)
    if not file then
        return false, err
    end

    for _, line in ipairs(lines) do
        file:write(line, "\n")
    end

    file:close()
    return true, nil
end
--[[
    追加行到文件
    @param path string 文件路径
    @param line string 行内容
    @return boolean, err
]]
function _M.append_line(path, line)
    local file, err = io.open(path, "a")
    if not file then
        return false, err
    end
    file:write(line, "\n")
    file:close()
    return true, nil
end
--[[
    读取 JSON 文件
    @param path string 文件路径
    @return table|nil, err
]]
function _M.read_json(path)
    local content, err = fs.read(path)
    if not content then
        return nil, err
    end

    -- 简单的 JSON 解析（避免外部依赖）
    local json_coder = require("cjson") or loadfile("xiyuan/platform/utils/json.lua")()

    -- 如果没有 cjson，使用内置简单解析
    if json_coder then
        return json_coder.decode(content)
    else
        -- 简单解析 JSON
        content = content:gsub("null", "nil")

        -- 处理布尔值
        content = content:gsub("true", "true")
        content = content:gsub("false", "false")

        -- 解析对象
        local obj_str = content:match("^%s*{(.-)}%s*$")
        if obj_str then
            local obj = {}
            for key, value in obj_str:gmatch('"([^"]+)"%s*:%s*([^{}[\n]+)') do
                obj[key] = tonumber(value) or (value == "true" and true) or (value == "false" and false) or value
            end
            return obj
        end

        -- 解析数组
        local arr_str = content:match("^%s*%[(.-)]%s*$")
        if arr_str then
            local arr = {}
            for item in arr_str:gmatch("[^{}[\n]+") do
                local trimmed = item:match("^%s*(.-)%s*$")
                if trimmed:match('^".*"$') then
                    table.insert(arr, trimmed:sub(2, -2))
                elseif tonumber(trimmed) then
                    table.insert(arr, tonumber(trimmed))
                end
            end
            return arr
        end

        return nil, "无法解析 JSON"
    end
end
--[[
    写入 JSON 文件
    @param path string 文件路径
    @param data table 数据
    @param pretty boolean 是否格式化
    @return boolean, err
]]
function _M.write_json(path, data, pretty)
    local json_coder = require("cjson") or loadfile("xiyuan.platform.utils.json")()

    local content
    if json_coder then
        if pretty then
            json_coder.encode_sort_keys(true)
        end
        content = json_coder.encode(data)
    else
        -- 简单序列化
        local function simple_serialize(t)
            if type(t) == "table" then
                local parts = {}
                for k, v in pairs(t) do
                    local key = type(k) == "string" and '"'..k..'"' or tostring(k)
                    local val = type(v) == "string" and '"'..v..'"' or tostring(v)
                    table.insert(parts, key..":"..val)
                end
                return "{"..table.concat(parts, ",").."}"
            end
            return tostring(t)
        end
        content = simple_serialize(data)
    end

    return fs.write(path, content)
end
--[[
    获取目录大小
    @param path string 目录路径
    @return number 字节数
]]
function _M.dirsize(path)
    local size = 0

    fs.walkdir(path, function(_, attr)
        if attr.mode == "file" then
            size = size + attr.size
        end
    end)

    return size
end
--[[
    查找文件
    @param root string 根目录
    @param pattern string 匹配模式
    @return table 文件列表
]]
function _M.find_files(root, pattern)
    local results = {}
    local pattern_re = require("xiyuan.platform.utils.pattern")

    fs.walkdir(root, function(fullpath, attr)
        if attr.mode == "file" then
            local name = path_utils.basename(fullpath)
            if pattern_re.match(name, pattern) then
                table.insert(results, fullpath)
            end
        end
    end)

    return results
end
--[[
    同步目录
    @param src string 源目录
    @param dst string 目标目录
    @param opts table 选项 {delete, ignore}
    @return boolean, err
]]
function _M.sync_dirs(src, dst, opts)
    opts = opts or {}

    -- 确保目标目录存在
    if not fs.exists(dst) then
        local ok, err = fs.mkdir(dst, true)
        if not ok then
            return false, err
        end
    end

    -- 复制新增和修改的文件
    local errors = {}

    fs.walkdir(src, function(src_path, attr)
        local rel_path = src_path:sub(#src + 2)
        local dst_path = path_utils.join(dst, rel_path)

        -- 忽略指定模式
        if opts.ignore then
            local pattern_re = require("xiyuan.platform.utils.pattern")
            if pattern_re.match(rel_path, opts.ignore) then
                return
            end
        end

        if attr.mode == "file" then
            local should_copy = true

            -- 检查是否需要复制
            if fs.exists(dst_path) then
                local src_mtime = fs.mtime(src_path)
                local dst_mtime = fs.mtime(dst_path)
                if src_mtime and dst_mtime and src_mtime <= dst_mtime then
                    should_copy = false
                end
            end

            if should_copy then
                local ok, err = fs.copy(src_path, dst_path)
                if not ok then
                    table.insert(errors, err)
                end
            end
        elseif attr.mode == "directory" then
            if not fs.exists(dst_path) then
                local ok, err = fs.mkdir(dst_path, true)
                if not ok then
                    table.insert(errors, err)
                end
            end
        end
    end)

    -- 删除目标中多余的文件（如果启用）
    if opts.delete then
        fs.walkdir(dst, function(dst_path)
            local rel_path = dst_path:sub(#dst + 2)
            local src_path = path_utils.join(src, rel_path)

            if not fs.exists(src_path) then
                fs.remove(dst_path)
            end
        end)
    end

    if #errors > 0 then
        return false, table.concat(errors, "\n")
    end

    return true, nil
end
--[[
    创建原子写入文件
    先写临时文件，再重命名
    @param path string 目标路径
    @param content string 内容
    @return boolean, err
]]
function _M.atomic_write(path, content)
    local tmp = fs.tmpfile("atomic")
    if not tmp then
        return false, "无法创建临时文件"
    end

    local ok, err = fs.write(tmp, content)
    if not ok then
        fs.remove(tmp)
        return false, err
    end

    -- 重命名到目标
    local _, _ = fs.move(tmp, path)
    if not ok then
        fs.remove(tmp)
        return false, err
    end

    return true, nil
end
--[[
    原子替换文件
    使用三步原子操作确保数据安全
    @param path string 目标路径
    @param new_content string 新内容
    @param backup boolean 是否备份原文件
    @return boolean, err
]]
function _M.atomic_replace(path, new_content, backup)
    local backup_path = path .. ".bak"

    -- 如果存在原文件，先备份
    if fs.exists(path) then
        if backup then
            local ok, err = fs.copy(path, backup_path)
            if not ok then
                return false, "备份失败: " .. err
            end
        end

        -- 原子写入
        local ok, err = _M.atomic_write(path, new_content)
        if not ok then
            -- 恢复备份
            if backup and fs.exists(backup_path) then
                fs.move(backup_path, path)
            end
            return false, err
        end

        -- 删除备份
        if backup and fs.exists(backup_path) then
            fs.remove(backup_path)
        end
    else
        -- 直接创建
        return fs.write(path, new_content)
    end

    return true, nil
end
return _M
