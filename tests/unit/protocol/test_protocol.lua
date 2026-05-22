--[[
协议模块（IMAP/SMTP/POP3/OAuth2/NetClient）已迁移至 Rust（rust/src/protocol/）
测试覆盖由 Rust 确保: cd rust && cargo test
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path
local Test = require("xiyan.test.XiYuanTest")
print("[XiYuanProtocol] 协议模块已迁移至 Rust — Lua 测试已移除")
Test:run()
