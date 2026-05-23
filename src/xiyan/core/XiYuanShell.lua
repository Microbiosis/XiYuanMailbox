--[[
XiYuanShell.lua — 系统调用薄封装 (委托 ext.platform.*)
V3.5.1: 移除全部 shell 命令降级路径，Rust 为唯一后端
]]
local Shell = {}

-- 平台检测 (委托 Rust 编译期常量)
local _os_name = nil
local function os_name()
    if not _os_name then _os_name = ext.platform.system.os_name() end
    return _os_name
end

function Shell.os() return os_name() end
function Shell.is_windows() return os_name() == "windows" end
function Shell.is_macos()   return os_name() == "macos" end
function Shell.is_linux()   return os_name() == "linux" end
function Shell.is_android() return os_name() == "android" end
function Shell.is_unix()    return os_name() ~= "windows" end

-- 文件系统 (委托 ext.platform.fs)
function Shell.exists(path)     return ext.platform.fs.exists(path) end
function Shell.is_dir(path)     return ext.platform.fs.is_dir(path) end
function Shell.is_file(path)    return ext.platform.fs.is_file(path) end
function Shell.file_size(path)  return ext.platform.fs.file_size(path) end
function Shell.file_mtime(path) return ext.platform.fs.file_mtime(path) end
function Shell.mkdir(path)      return ext.platform.fs.mkdir(path) end
function Shell.remove(path)     return ext.platform.fs.remove(path) end
function Shell.list_dir(path)   return ext.platform.fs.list_dir(path) end

-- 系统目录 (委托 ext.platform.dirs)
function Shell.home_dir()   return ext.platform.dirs.home() end
function Shell.temp_dir()   return ext.platform.dirs.temp() end
function Shell.cwd()        return ext.platform.fs.cwd() end
function Shell.cpu_count()  return ext.platform.system.cpu_count() end
function Shell.env(name)    return ext.platform.system.env(name) end

-- 兼容别名 (旧代码调用)
function Shell.exec(cmd)        return os.execute(cmd) == 0 end
function Shell.exec_quiet(cmd)  return os.execute(cmd .. (Shell.is_windows() and " >NUL 2>&1" or " >/dev/null 2>&1")) == 0 end
function Shell.popen(cmd, mode) return io.popen(cmd, mode or "r") end

return Shell
