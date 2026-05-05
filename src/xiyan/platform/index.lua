--[[
platform/index.lua - XiYuan Mailbox 平台层索引

汐源邮箱 - 潮汐之源，连接无限

跨平台适配层，统一导出各平台实现。
]]

local XiYuanPlatform = require("xiyan.platform.XiYuanPlatform")

return {
    -- 核心平台抽象
    Platform = XiYuanPlatform,

    -- 延迟加载各平台实现
    Linux = setmetatable({}, {
        __call = function()
            return require("xiyan.platform.XiYuanPlatformLinux")
        end,
    }),
    MacOS = setmetatable({}, {
        __call = function()
            return require("xiyan.platform.XiYuanPlatformMacOS")
        end,
    }),
    Windows = setmetatable({}, {
        __call = function()
            return require("xiyan.platform.XiYuanPlatformWindows")
        end,
    }),
    Android = setmetatable({}, {
        __call = function()
            return require("xiyan.platform.XiYuanPlatformAndroid")
        end,
    }),

    -- 获取当前平台实现
    current = function()
        local platform = XiYuanPlatform.detect()
        if platform == "windows" then
            return require("xiyan.platform.XiYuanPlatformWindows")
        elseif platform == "macos" then
            return require("xiyan.platform.XiYuanPlatformMacOS")
        elseif platform == "android" then
            return require("xiyan.platform.XiYuanPlatformAndroid")
        else
            return require("xiyan.platform.XiYuanPlatformLinux")
        end
    end,
}
