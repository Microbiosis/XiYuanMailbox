-- xiyan/init.lua — 主入口垫片
-- 将 require("xiyan") 映射到核心子模块

local xiyan = {}

-- 预加载子模块
xiyan.core = require("xiyan.core")
xiyan.test = { XiYuanTest = require("xiyan.test.XiYuanTest") }

-- 便捷访问
xiyan.Strings = xiyan.core.Strings
xiyan.Paths = xiyan.core.Paths
xiyan.Config = xiyan.core.Config
xiyan.Log = xiyan.core.Log
xiyan.JSON = xiyan.core.JSON
xiyan.Utils = xiyan.core.Utils

package.loaded["xiyan"] = xiyan

return xiyan
