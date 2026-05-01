rockspec_format = 3
version = "3.2.0-1"
package = "xiyuan-mailbox"

source = {
    url = "git+https://github.com/xiyuan-mailbox/xiyuan-mailbox.git",
    tag = "v3.2.0",
}

description = {
    summary = "汐源邮箱 - 潮汐之源，连接无限",
    detailed = [[
XiYuan Mailbox (汐源邮箱) 是一款面向追求品质生活的用户设计的原生桌面邮件系统。

主要特性：
- 端到端加密保护隐私
- 高效的批量邮件处理
- 多端实时同步
- 跨平台支持 (Linux/Windows/macOS)
- 离线操作支持
- 丰富的插件生态
- 多语言支持
    ]],
    homepage = "https://github.com/xiyuan-mailbox/xiyuan-mailbox",
    license = "AGPL-3.0-or-later",
    maintainer = "XiYuan Team <team@xiyuan-mailbox.org>",
}

dependencies = {
    "lua >= 5.4, < 5.6",
}

build = {
    type = "make",

    build_variables = {
        LUA = "$(LUA)",
        LUA_INCDIR = "$(LUA_INCDIR)",
        LUA_LIBDIR = "$(LUA_LIBDIR)",
    },

    install_variables = {
        LUA = "$(LUA)",
        LUA_INCDIR = "$(LUA_INCDIR)",
        LUA_LIBDIR = "$(LUA_LIBDIR)",
        PREFIX = "$(PREFIX)",
    },

    patches = {
        "patches/lua5.4-compat.patch",
    },
}

test = {
    type = "make",
    test_target = "test",
}
