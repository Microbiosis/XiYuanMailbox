--[[
XiYuanDictionary + XiYuanSpellChecker 已迁移至 Rust（rust/src/spell/）
测试覆盖由 Rust 确保: cd rust && cargo test
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path
local XiYuanTest = require("xiyan.test.XiYuanTest")
print("[Spell] 拼写检查模块已迁移至 Rust — Lua 测试已移除")
XiYuanTest:run()
