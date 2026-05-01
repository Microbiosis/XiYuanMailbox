--[[
version.lua - XiYuan Mailbox 版本信息

汐源邮箱 - 潮汐之源，连接无限

此文件包含 XiYuan Mailbox 的版本信息，由构建系统自动生成。
]]

return {
    VERSION = {
        major = 3,
        minor = 1,
        patch = 0,
        string = "3.1.0",
        codename = "Ocean",
        build = "20260501",
    },

    DEPENDENCIES = {
        lua = "5.5",
        lua_jit = "2.1",
        openssl = "1.1.0",
        sqlite = "3.30",
    },

    BUILD_INFO = {
        timestamp = os.date("%Y-%m-%d %H:%M:%S"),
        git_commit = os.getenv("GIT_COMMIT") or "unknown",
        build_type = os.getenv("BUILD_TYPE") or "release",
    },
}
