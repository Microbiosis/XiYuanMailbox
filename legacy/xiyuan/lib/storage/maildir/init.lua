--[[
    Maildir Module - Unified Entry Point
    Maildir 模块 - 统一入口

    新架构: 所有子模块通过此入口导出，不再引用旧 API。

    Usage:
        local maildir = require("xiyuan.lib.storage.maildir")
        local reader = maildir.reader
        local writer = maildir.writer
        local index = maildir.index
]]
local _M = {}
-- 懒加载子模块
local _reader = nil
local _writer = nil
local _index = nil
local _lock = nil
--- 获取 reader 模块
---@return table reader 模块
function _M.reader()
    if not _reader then
        _reader = require("xiyuan.lib.storage.maildir.reader")
    end
    return _reader
end
--- 获取 writer 模块
---@return table writer 模块
function _M.writer()
    if not _writer then
        _writer = require("xiyuan.lib.storage.maildir.writer")
    end
    return _writer
end
--- 获取 index 模块
---@return table index 模块
function _M.index()
    if not _index then
        _index = require("xiyuan.lib.storage.maildir.index")
    end
    return _index
end
--- 获取 lock 模块
---@return table lock 模块
function _M.lock()
    if not _lock then
        _lock = require("xiyuan.lib.storage.maildir.lock")
    end
    return _lock
end
-- 预加载模块
local _preloaded = {
    reader = require("xiyuan.lib.storage.maildir.reader"),
    writer = require("xiyuan.lib.storage.maildir.writer"),
    index = require("xiyuan.lib.storage.maildir.index"),
    lock = require("xiyuan.lib.storage.maildir.lock"),
}
_M.reader = _preloaded.reader
_M.writer = _preloaded.writer
_M.index = _preloaded.index
_M.lock = _preloaded.lock
-- 路径分隔符
local sep = package.config:sub(1, 1)
-- 依赖
local platform = require("xiyuan.lib.utils.platform")
-- Maildir 子目录
local subdirs = {"new", "cur", "tmp"}
-- Maildir 类
local Maildir = {}
Maildir.__index = Maildir
_M.Maildir = Maildir
--- 创建新的 Maildir 存储
---@param path string 存储路径
---@return table Maildir 对象
function _M.new(path)
    local instance = setmetatable({}, Maildir)
    instance.path = path or "./maildir"
    instance:init()
    return instance
end
--- 初始化 Maildir 目录结构
---@return boolean 是否成功
function Maildir:init()
    platform.mkdir(self.path)

    for _, subdir in ipairs(subdirs) do
        platform.mkdir(self.path .. sep .. subdir)
    end

    self.hostname = "localhost"
    self.pid = 0

    return true
end
-- 委托读取方法
Maildir.read = _preloaded.reader.read_email
Maildir.list_new = _preloaded.reader.list_new
Maildir.list_cur = _preloaded.reader.list_cur
Maildir.list_dir = _preloaded.reader.list_files
Maildir.count = _preloaded.reader.count
Maildir.parse_flags = _preloaded.reader.parse_flags
-- 委托写入方法
Maildir.save = _preloaded.writer.save
Maildir.delete = _preloaded.writer.delete
Maildir.set_flags = _preloaded.writer.set_flags
Maildir.make_unique_filename = _preloaded.writer.make_unique_filename
--- 锁定 Maildir
function Maildir:lock()
    return _preloaded.lock.MaildirLock.new(self.path):acquire()
end
--- 解锁 Maildir
function Maildir:unlock()
    return _preloaded.lock.MaildirLock.new(self.path):release()
end
--- 创建新索引
---@param options table 索引选项
---@return table 索引实例
function Maildir:new_index(options)
    return _preloaded.index.MaildirIndex.new(self, options)
end
-- 版本信息
_M._VERSION = "v1.0.0"
return _M
