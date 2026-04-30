--[[
  xiyuan_signature/init.lua - 多签名管理

  提供签名创建、编辑、切换和模板支持
]]

local xiyuan_signature = {
    version = "2.0.0",
}

local Signature = require("xiyuan_signature.manager")
local SignatureEditor = require("xiyuan_signature.editor")

xiyuan_signature.Signature = Signature
xiyuan_signature.Editor = SignatureEditor

return xiyuan_signature
