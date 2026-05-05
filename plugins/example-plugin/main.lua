--[[
main.lua - Example Plugin Main Entry

汐源邮箱示例插件

插件主入口文件。
]]

local example_plugin = {}

-- 插件实例
local plugin_instance = nil

-- 初始化
example_plugin.on_load = function(self)
    print("[ExamplePlugin] Plugin loaded")

    -- 初始化配置
    local config = xiyan.config.get("plugins.example-plugin", {})
    self.config = config or {}

    return true
end

-- 启用
example_plugin.on_enable = function(self)
    print("[ExamplePlugin] Plugin enabled")
    print("[ExamplePlugin] Greeting: " .. (self.config.greeting or "Hello!"))

    -- 注册事件处理器
    xiyan.events.on("mail.received", function(mail)
        print("[ExamplePlugin] New mail received: " .. (mail.subject or "No Subject"))
    end)

    return true
end

-- 禁用
example_plugin.on_disable = function(self)
    print("[ExamplePlugin] Plugin disabled")
    return true
end

-- 卸载
example_plugin.on_uninstall = function(self)
    print("[ExamplePlugin] Plugin uninstalled")
    return true
end

-- 测试函数
example_plugin.test = function(message)
    print("[ExamplePlugin] Test: " .. (message or "Hello!"))
    return true
end

-- 工具函数
example_plugin.utils = {
    hello = function(name)
        return "Hello, " .. (name or "World") .. "!"
    end,

    uuid = function()
        return xiyan.utils.uuid()
    end,
}

return example_plugin
