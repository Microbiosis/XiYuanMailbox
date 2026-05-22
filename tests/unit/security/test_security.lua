--[[
XiYuanE2EE + XiYuanKeyManager + XiYuanPGP 已迁移至 Rust
（rust/src/e2ee/, rust/src/crypto/, rust/src/pgp.rs）
测试覆盖由 Rust 确保: cd rust && cargo test
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path
local Test = require("xiyan.test.XiYuanTest")
print("[Security] E2EE/KeyManager 已迁移至 Rust — Lua 测试已移除")
Test:run()
