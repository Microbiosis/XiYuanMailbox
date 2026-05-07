--[[
manifest.lua - Example Plugin Manifest

汐源邮箱示例插件

这是一个示例插件，演示插件系统的使用方法。
]]

return {
    -- 插件标识
    id = "example-plugin",
    name = "Example Plugin",
    version = "1.0.0",
    author = "XiYuan Team",
    description = "An example plugin demonstrating the plugin system",

    -- 插件类型
    type = "integration",

    -- 兼容性
    xiyan_version = ">=3.4.0",

    -- 权限
    allow_network = false,
    allow_file_write = true,

    -- 允许加载的模块
    allowed_modules = {
        "xiyan.core.XiYuanConfig",
        "xiyan.core.XiYuanLog",
    },

    -- 依赖
    dependencies = {},

    -- 配置默认值
    default_config = {
        enabled = true,
        greeting = "Hello, World!",
    },

    -- 入口点
    main = "main.lua",
}
