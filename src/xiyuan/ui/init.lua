--[[
    UI 统一入口 / UI Unified Entry Point

    提供统一的 UI 接口，自动加载适配层
    Unified UI interface, auto-load adapter layer

    使用方式 / Usage:
        local ui = require("xiyuan.ui")

        -- 初始化
        ui.init({mode = "cli"})

        -- 输出
        ui.success("Done")
        ui.error("Failed")

        -- 交互
        local name = ui.input("Name:")
        local ok = ui.confirm("Continue?")

        -- 表格
        ui.table({{"A", 1}, {"B", 2}}, {"Name", "Value"})

        -- 主题
        ui.set_theme("dark")

    @module xiyuan.ui
]]

-- 导出适配层
return require("xiyuan.ui.adapter")
