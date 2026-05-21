--[[
platform/index.lua - XiYuan Mailbox 平台层索引 (薄封装)

汐源邮箱 - 潮汐之源，连接无限

所有平台功能委托给 Rust ext.platform.* 模块组。
仅保留常量定义和便捷查询方法。
]]

local Platform = {}

-- 平台常量 (与 Rust std::env::consts 对齐)
Platform.PLATFORM = {
    LINUX = "linux",
    WINDOWS = "windows",
    MACOS = "macos",
    ANDROID = "android",
    UNKNOWN = "unknown",
}

-- 架构常量 (与 Rust std::env::consts::ARCH 对齐)
Platform.ARCH = {
    X86_64 = "x86_64",
    X86 = "x86",
    ARM64 = "arm64",
    ARM32 = "arm32",
    RISCV64 = "riscv64",
    RISCV32 = "riscv32",
    UNKNOWN = "unknown",
}

-- 平台检测委托给 Rust (pcall 保护 Rust 后端不可用的情况)
function Platform.detect()
    local ok, name = pcall(function()
        return ext.platform.system.os_name()
    end)
    if ok then
        return name
    end
    return Platform.PLATFORM.LINUX -- 最终回退
end

-- 便捷判断方法
function Platform.is_linux()
    return Platform.detect() == Platform.PLATFORM.LINUX
end

function Platform.is_windows()
    return Platform.detect() == Platform.PLATFORM.WINDOWS
end

function Platform.is_macos()
    return Platform.detect() == Platform.PLATFORM.MACOS
end

function Platform.is_android()
    return Platform.detect() == Platform.PLATFORM.ANDROID
end

return Platform
