--[[
    文件系统层统一入口
    提供跨平台文件系统操作API

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local runtime = require("xiyuan.platform.runtime")
local path_utils = require("xiyuan.platform.utils.path")
-- 检测可用的文件系统后端
local fs_backend = runtime.fs_backend()
-- 根据后端加载实现
local backend = nil
if fs_backend == "lfs" then
    backend = require("xiyuan.platform._M.backend_lfs")
else
    error("无可用的文件系统后端，请安装 LuaFileSystem")
end
local _M = {}
--[[
    读取文件内容
    @param path string 文件路径
    @return string|nil 内容，err错误
]]
function _M.read(path)
    return backend.read(path)
end
--[[
    写入文件内容
    @param path string 文件路径
    @param content string 内容
    @return boolean, err
]]
function _M.write(path, content)
    return backend.write(path, content)
end
--[[
    追加写入文件
    @param path string 文件路径
    @param content string 内容
    @return boolean, err
]]
function _M.append(path, content)
    return backend.append(path, content)
end
--[[
    检查路径是否存在
    @param path string 路径
    @return boolean
]]
function _M.exists(path)
    return backend.exists(path)
end
--[[
    检查是否为目录
    @param path string 路径
    @return boolean
]]
function _M.isdir(path)
    return backend.isdir(path)
end
--[[
    检查是否为文件
    @param path string 路径
    @return boolean
]]
function _M.isfile(path)
    return backend.isfile(path)
end
--[[
    创建目录
    @param path string 目录路径
    @param recursive boolean 是否递归创建
    @return boolean, err
]]
function _M.mkdir(path, recursive)
    if recursive then
        return backend.mkdir_recursive(path)
    end
    return backend.mkdir(path)
end
--[[
    删除目录
    @param path string 目录路径
    @param recursive boolean 是否递归删除
    @return boolean, err
]]
function _M.rmdir(path, recursive)
    if recursive then
        return backend.rmdir_recursive(path)
    end
    return backend.rmdir(path)
end
--[[
    列出目录内容
    @param path string 目录路径
    @return iterator or table
]]
function _M.listdir(path)
    return backend.listdir(path)
end
--[[
    遍历目录（迭代器版本）
    @param path string 目录路径
    @param callback function(path, attr) 回调函数
]]
function _M.walkdir(path, callback)
    backend.walkdir(path, callback)
end
--[[
    复制文件
    @param src string 源路径
    @param dst string 目标路径
    @return boolean, err
]]
function _M.copy(src, dst)
    return backend.copy(src, dst)
end
--[[
    移动文件
    @param src string 源路径
    @param dst string 目标路径
    @return boolean, err
]]
function _M.move(src, dst)
    return backend.move(src, dst)
end
--[[
    删除文件
    @param path string 文件路径
    @return boolean, err
]]
function _M.remove(path)
    return backend.remove(path)
end
--[[
    获取文件属性
    @param path string 路径
    @return table|nil 属性表
]]
function _M.stat(path)
    return backend.stat(path)
end
--[[
    获取文件大小
    @param path string 路径
    @return number|nil 大小（字节）
]]
function _M.size(path)
    return backend.size(path)
end
--[[
    获取文件修改时间
    @param path string 路径
    @return number|nil 时间戳
]]
function _M.mtime(path)
    return backend.mtime(path)
end
--[[
    获取文件创建时间
    @param path string 路径
    @return number|nil 时间戳
]]
function _M.ctime(path)
    return backend.ctime(path)
end
--[[
    获取文件访问权限
    @param path string 路径
    @return string|nil 权限字符串
]]
function _M.mode(path)
    return backend.mode(path)
end
--[[
    设置文件修改时间
    @param path string 路径
    @param mtime number 时间戳
    @return boolean, err
]]
function _M.setmtime(path, mtime)
    return backend.setmtime(path, mtime)
end
--[[
    创建文件锁
    @param path string 锁文件路径
    @param mode string 锁模式 "shared" | "exclusive"
    @return table|nil 锁对象
]]
function _M.lock(path, mode)
    return backend.lock(path, mode)
end
--[[
    获取路径处理工具
    @return table 路径工具
]]
function _M.path()
    return path_utils
end
--[[
    获取当前工作目录
    @return string 目录路径
]]
function _M.cwd()
    return backend.cwd()
end
--[[
    更改当前工作目录
    @param path string 目录路径
    @return boolean, err
]]
function _M.chdir(path)
    return backend.chdir(path)
end
--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.tmpdir()
    return backend.tmpdir()
end
--[[
    创建临时文件
    @param prefix string 前缀
    @return string|nil 文件路径
]]
function _M.tmpfile(prefix)
    return backend.tmpfile(prefix)
end
--[[
    获取文件后端类型
    @return string 后端名称
]]
function _M.backend()
    return fs_backend
end
--[[
    获取路径分隔符
    @return string 分隔符
]]
function _M.sep()
    return path_utils.sep
end
--[[
    规范化路径
    @param p string 路径
    @return string
]]
function _M.normalize(p)
    return path_utils.normalize(p)
end
--[[
    连接路径
    @param ... string 路径片段
    @return string
]]
function _M.join(...)
    return path_utils.join(...)
end
--[[
    获取目录名
    @param p string 路径
    @return string
]]
function _M.dirname(p)
    return path_utils.dirname(p)
end
--[[
    获取文件名
    @param p string 路径
    @return string
]]
function _M.basename(p)
    return path_utils.basename(p)
end
--[[
    获取文件扩展名
    @param p string 路径
    @return string
]]
function _M.extname(p)
    return path_utils.extname(p)
end
return _M
