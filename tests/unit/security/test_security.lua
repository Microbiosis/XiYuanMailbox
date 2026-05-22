--[[
XiYuanE2EE + XiYuanKeyManager 已迁移至 Rust（rust/src/e2ee/, rust/src/crypto/）
测试覆盖由 Rust 确保: cd rust && cargo test

XiYuanPGP 仍为 Lua 模块 (src/xiyan/crypto/XiYuanPGP.lua)
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path
local Test = require("xiyan.test.XiYuanTest")
print("[Security] E2EE/KeyManager 已迁移至 Rust — Lua 测试已移除")
Test:run()
