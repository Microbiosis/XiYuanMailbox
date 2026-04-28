--[[
    Configuration Path Resolution Module
    配置路径解析模块

    纯 LuaFileSystem 实现，无 shell 命令 fallback

    Handles XDG-compliant path resolution
    处理 XDG 兼容的路径解析
]]
local _M = {}
-- 依赖模块
local platform = require("xiyuan.lib.utils.platform")
-- ============================================================================
-- LuaFileSystem (必需依赖)
-- 优先使用项目内 libs/_lfs.lua，兼容系统 lfs
-- ============================================================================
local lfs_ok, lfs = pcall(require, "_lfs")
if not lfs_ok then
    -- 回退到系统 lfs
    lfs_ok, lfs = pcall(require, "lfs")
end
if not lfs_ok then
    error("【致命错误】缺少 LuaFileSystem (lfs) 依赖\n" ..
          "请安装: luarocks install luafilesystem\n" ..
          "或联系开发者获取支持。")
end
-- ============================================================================
-- XDG Path Resolution / XDG 路径解析
-- ============================================================================
--[[
    Resolve path using XDG standard or custom path
    使用XDG标准或自定义路径解析路径
    @param path string|nil User provided path / 用户提供的路径
    @param path_type string Path type: "storage" | "log" / 路径类型
    @return string Resolved absolute path / 解析后的绝对路径
]]
local function resolve_xdg_path(path, path_type)
    if path_type == "storage" then
        return platform.get_storage_dir(nil)
    elseif path_type == "log" then
        return platform.get_log_dir(nil)
    end
    return path
end
--[[
    Get current working directory (纯 LuaFileSystem)
    安全获取当前工作目录
    @return string Current working directory / 当前工作目录
    @return string|nil 错误信息
]]
function _M.get_cwd()
    -- 使用 LuaFileSystem 获取当前目录
    local ok, dir = pcall(lfs.currentdir)
    if ok and dir then
        return dir
    end

    -- 不再有 fallback，必须报错
    error("【致命错误】无法获取当前工作目录\n" ..
          "LuaFileSystem currentdir() 失败\n" ..
          "请确保已安装 LuaFileSystem 并报告此问题。")
end
--[[
    Convert relative path to absolute path
    将相对路径转换为绝对路径
    @param path string Relative path / 相对路径
    @return string Absolute path / 绝对路径
    @return string|nil 错误信息
]]
function _M.to_absolute_path(path)
    local cwd, err = _M.get_cwd()
    if not cwd then
        return nil, err
    end
    return cwd .. platform.sep .. path
end
--[[
    Resolve path (supports relative paths and XDG standard paths)
    解析路径 (支持相对路径和XDG标准路径)
    @param path string|nil User provided path, nil uses XDG standard
    @param type string Path type: "storage" | "log"
    @return string Resolved absolute path
    @return string|nil 错误信息
]]
function _M.resolve(path, type)
    -- Use XDG standard path when path is nil / 路径为nil时使用XDG标准路径
    if not path then
        return resolve_xdg_path(path, type)
    end

    -- Handle non-string paths early / 提前处理非字符串路径
    if type(path) ~= "string" or path == "" then
        return path
    end

    -- Convert relative paths to absolute / 将相对路径转换为绝对路径
    if path:sub(1, 1) == "." then
        local abs_path, err = _M.to_absolute_path(path)
        if not abs_path then
            error("路径转换失败: " .. tostring(err))
        end
        return abs_path
    end

    return path
end
--[[
    检查路径是否存在
    @param path string 路径
    @return boolean 是否存在
]]
function _M.exists(path)
    local ok, attr = pcall(lfs.attributes, path)
    return ok and attr ~= nil
end
--[[
    检查是否为目录
    @param path string 路径
    @return boolean 是否为目录
]]
function _M.is_directory(path)
    local ok, attr = pcall(lfs.attributes, path)
    return ok and attr and attr.mode == "directory"
end
return _M
