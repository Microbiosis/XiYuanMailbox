--[[
XiYuanCleanupWizard 已迁移至 Rust（rust/src/cleanup/）
测试覆盖由 Rust 确保: cd rust && cargo test

XiYuanAnalyzer + XiYuanQuota 仍为 Lua 模块（src/xiyan/tools/）
]]

package.path = "./src/?.lua;./src/?/init.lua;./src/xiyan/?.lua;./src/xiyan/tools/?.lua;" .. package.path
local Test = require("xiyan.test.XiYuanTest")
print("[Cleanup] XiYuanCleanupWizard 已迁移至 Rust — Lua 测试已移除")
Test:run()
