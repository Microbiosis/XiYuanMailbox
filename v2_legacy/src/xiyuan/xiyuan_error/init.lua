---
--- 汐源邮箱错误处理入口
--- 整合 error, codes, handler 模块
---

local xiyuan_error = {}

-- 加载子模块
local error = require("xiyuan.xiyuan_error.error")
local codes = require("xiyuan.xiyuan_error.codes")
local handler = require("xiyuan.xiyuan_error.handler")

-- 导出子模块
xiyuan_error.error = error
xiyuan_error.codes = codes
xiyuan_error.handler = handler

-- ============================================
-- 导出错误创建函数
-- ============================================

xiyuan_error.new = error.new
xiyuan_error.system = error.system
xiyuan_error.network = error.network
xiyuan_error.protocol = error.protocol
xiyuan_error.storage = error.storage
xiyuan_error.auth = error.auth
xiyuan_error.config = error.config
xiyuan_error.validation = error.validation
xiyuan_error.user = error.user
xiyuan_error.internal = error.internal

-- ============================================
-- 导出断言函数
-- ============================================

xiyuan_error.assert = error.assert
xiyuan_error.assert_not_nil = error.assert_not_nil
xiyuan_error.assert_not_empty = error.assert_not_empty
xiyuan_error.assert_type = error.assert_type
xiyuan_error.assert_in = error.assert_in

-- ============================================
-- 导出转换函数
-- ============================================

xiyuan_error.from_string = error.from_string
xiyuan_error.from_table = error.from_table
xiyuan_error.from_pcall = error.from_pcall

-- ============================================
-- 导出比较函数
-- ============================================

xiyuan_error.equals = error.equals
xiyuan_error.matches = error.matches

-- ============================================
-- 导出处理函数
-- ============================================

xiyuan_error.handle = handler.process
xiyuan_error.safe_call = handler.safe_call
xiyuan_error.call_with_fallback = handler.call_with_fallback
xiyuan_error.set_default_handler = handler.set_default
xiyuan_error.get_default_handler = handler.get_default
xiyuan_error.register_handler = handler.register
xiyuan_error.unregister_handler = handler.unregister

-- ============================================
-- 创建错误处理器
-- ============================================

xiyuan_error.create_handler = handler.new
xiyuan_error.log_only = handler.log_only
xiyuan_error.ignore_all = handler.ignore_all
xiyuan_error.with_retry = handler.retry
xiyuan_error.with_fallback = handler.with_fallback

-- ============================================
-- 错误统计和历史
-- ============================================

xiyuan_error.get_stats = handler.get_stats
xiyuan_error.get_history = handler.get_history
xiyuan_error.clear_history = handler.clear_history

-- ============================================
-- 错误码常量
-- ============================================

xiyuan_error.CATEGORIES = codes.CATEGORIES
xiyuan_error.SYSTEM = codes.SYSTEM
xiyuan_error.NETWORK = codes.NETWORK
xiyuan_error.PROTOCOL = codes.PROTOCOL
xiyuan_error.STORAGE = codes.STORAGE
xiyuan_error.AUTH = codes.AUTH
xiyuan_error.CONFIG = codes.CONFIG
xiyuan_error.VALIDATION = codes.VALIDATION
xiyuan_error.USER = codes.USER
xiyuan_error.INTERNAL = codes.INTERNAL

-- ============================================
-- 快捷方法
-- ============================================

--- 快速创建系统错误
function xiyuan_error.sys(code, message, detail)
    return xiyuan_error.system(code, message, detail)
end

--- 快速创建网络错误
function xiyuan_error.net(code, message, detail)
    return xiyuan_error.network(code, message, detail)
end

--- 快速创建协议错误
function xiyuan_error.prot(code, message, detail)
    return xiyuan_error.protocol(code, message, detail)
end

--- 快速创建存储错误
function xiyuan_error.sto(code, message, detail)
    return xiyuan_error.storage(code, message, detail)
end

--- 快速创建认证错误
function xiyuan_error.auth(code, message, detail)
    return xiyuan_error.auth(code, message, detail)
end

--- 快速创建配置错误
function xiyuan_error.cfg(code, message, detail)
    return xiyuan_error.config(code, message, detail)
end

--- 快速创建验证错误
function xiyuan_error.val(code, message, detail)
    return xiyuan_error.validation(code, message, detail)
end

--- 快速创建用户错误
function xiyuan_error.usr(code, message, detail)
    return xiyuan_error.user(code, message, detail)
end

--- 快速创建内部错误
function xiyuan_error.int(code, message, detail)
    return xiyuan_error.internal(code, message, detail)
end

-- ============================================
-- 初始化全局处理器
-- ============================================

-- 设置默认的错误处理器
local default_handler = xiyuan_error.create_handler({
    strategy = handler.STRATEGIES.THROW,
})

xiyuan_error.set_default_handler(default_handler)

-- 注册全局错误处理
if pcall(require, "xiyuan.xiyuan_event") then
    local event = require("xiyuan.xiyuan_event")

    -- 错误发生时记录到日志
    event.on("error:occur", function(err_data)
        if err_data and err_data.error then
            -- 可以在这里添加额外的错误处理逻辑
        end
    end)
end

return xiyuan_error
