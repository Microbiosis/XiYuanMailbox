--[[
protocol/index.lua - XiYuan Mailbox 协议层索引

V3.5.1: 协议模块已迁移至 Rust protocol/ 模块。
本文件保留为兼容性占位，协议操作通过 ext.mail 全局 API 访问。
]]

local M = {}

--- 协议层已迁移到 Rust。协议操作请使用 _G.ext.mail.*
-- @function list_modules
-- @return table 空表（协议模块已迁移）
function M.list_modules()
    return {}
end

return M
