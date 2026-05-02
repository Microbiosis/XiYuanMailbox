#!/usr/bin/env lua
--[[
    annotate_XiYuanPaths.lua - XiYuanPaths.lua 专用翻译脚本
]]

local TRANSLATIONS = {
    -- 路径操作
    join = {"连接路径组件", "Join path components"},
    normalize = {"规范化路径", "Normalize path"},
    absolute = {"转换为绝对路径", "Convert to absolute path"},
    relative = {"获取相对路径", "Get relative path"},
    parent = {"获取父目录路径", "Get parent directory path"},
    filename = {"获取文件名", "Get filename"},
    basename = {"获取文件基名", "Get file basename"},
    extension = {"获取文件扩展名", "Get file extension"},
    stem = {"获取文件干名（不含扩展名）", "Get file stem without extension"},
    exists = {"检查路径是否存在", "Check if path exists"},
    is_absolute = {"检查是否为绝对路径", "Check if path is absolute"},
    is_relative = {"检查是否为相对路径", "Check if path is relative"},
    is_directory = {"检查是否为目录", "Check if path is directory"},
    is_file = {"检查是否为文件", "Check if path is file"},
    is_symlink = {"检查是否为符号链接", "Check if path is symlink"},
    is_root = {"检查是否为根路径", "Check if path is root"},
    is_empty = {"检查路径是否为空", "Check if path is empty"},

    -- 目录操作
    list = {"列出目录内容", "List directory contents"},
    list_all = {"递归列出目录内容", "Recursively list directory contents"},
    mkdir = {"创建目录", "Create directory"},
    mkdir_all = {"递归创建目录", "Create directory recursively"},
    rmdir = {"删除空目录", "Remove empty directory"},
    remove = {"删除文件或空目录", "Remove file or empty directory"},
    remove_all = {"递归删除", "Recursively remove"},
    copy = {"复制文件", "Copy file"},
    copy_all = {"递归复制", "Recursively copy"},
    move = {"移动文件或目录", "Move file or directory"},
    rename = {"重命名文件或目录", "Rename file or directory"},
    touch = {"创建空文件或更新修改时间", "Touch file (create/update)"},
    readlink = {"读取符号链接目标", "Read symlink target"},

    -- 文件操作
    read = {"读取文件内容", "Read file content"},
    read_lines = {"读取文件所有行", "Read all lines from file"},
    read_bytes = {"读取文件字节", "Read file bytes"},
    write = {"写入文件内容", "Write file content"},
    write_lines = {"写入文件多行", "Write lines to file"},
    append = {"追加文件内容", "Append to file"},
    lines = {"创建文件行迭代器", "Create file lines iterator"},

    -- 文件信息
    size = {"获取文件大小", "Get file size"},
    mtime = {"获取修改时间", "Get modification time"},
    ctime = {"获取创建时间", "Get creation time"},
    atime = {"获取访问时间", "Get access time"},
    mode = {"获取文件权限", "Get file mode"},
    inode = {"获取 inode 编号", "Get inode number"},

    -- 文件属性
    is_readable = {"检查是否可读", "Check if path is readable"},
    is_writable = {"检查是否可写", "Check if path is writable"},
    is_executable = {"检查是否可执行", "Check if path is executable"},
    is_hidden = {"检查是否为隐藏文件", "Check if path is hidden"},

    -- 路径转换
    to_posix = {"转换为 POSIX 路径", "Convert to POSIX path"},
    to_windows = {"转换为 Windows 路径", "Convert to Windows path"},
    to_uri = {"转换为 URI", "Convert to URI"},
    from_uri = {"从 URI 转换", "Convert from URI"},
    expand = {"展开路径", "Expand path"},
    resolve = {"解析路径", "Resolve path"},

    -- 工具函数
    matches = {"检查路径匹配模式", "Check if path matches pattern"},
    relative_to = {"计算相对路径", "Calculate relative path to"},
    common_prefix = {"计算公共前缀", "Calculate common prefix"},
    split = {"分割路径", "Split path"},
    chunksize = {"获取最佳块大小", "Get optimal chunk size"},
}

local file = io.open("src/xiyan/core/XiYuanPaths.lua", "r")
if not file then
    print("Cannot open XiYuanPaths.lua")
    os.exit(1)
end

local lines = {}
for line in file:lines() do
    table.insert(lines, line)
end
file:close()

local modified = 0

for i, line in ipairs(lines) do
    -- 查找函数定义
    local func_name = line:match("function XiYuanPaths:([%w_]+)")
    if not func_name then
        func_name = line:match("function XiYuanPaths%.([%w_]+)")
    end
    if not func_name then
        func_name = line:match("local function ([%w_]+)")
    end

    if func_name and TRANSLATIONS[func_name] then
        -- 检查是否已有双语注释
        local has_comment = false
        for j = math.max(1, i - 3), i - 1 do
            if lines[j]:match("@en") then
                has_comment = true
                break
            end
        end

        if not has_comment then
            -- 查找或创建 --- 注释行
            local inserted = false
            for j = math.max(1, i - 3), i - 1 do
                if lines[j]:match("^%s*---") then
                    -- 添加英文翻译
                    lines[j] = lines[j] .. " @en " .. TRANSLATIONS[func_name][2]
                    inserted = true
                    modified = modified + 1
                    print(string.format("  + %s: %s", func_name, TRANSLATIONS[func_name][1]))
                    break
                elseif lines[j]:match("^%s*--") then
                    -- 替换为双语
                    lines[j] = "--- " .. TRANSLATIONS[func_name][1] .. " @en " .. TRANSLATIONS[func_name][2]
                    inserted = true
                    modified = modified + 1
                    print(string.format("  + %s: %s", func_name, TRANSLATIONS[func_name][1]))
                    break
                end
            end

            if not inserted then
                -- 在函数前插入注释
                local comment = "--- " .. TRANSLATIONS[func_name][1] .. " @en " .. TRANSLATIONS[func_name][2]
                table.insert(lines, i, comment)
                modified = modified + 1
                print(string.format("  + %s: %s (inserted)", func_name, TRANSLATIONS[func_name][1]))
            end
        end
    end
end

if modified > 0 then
    local file = io.open("src/xiyan/core/XiYuanPaths.lua", "w")
    if file then
        for _, line in ipairs(lines) do
            file:write(line, "\n")
        end
        file:close()
        print(string.format("\nModified: %d functions", modified))
    end
else
    print("\nNo changes needed")
end
