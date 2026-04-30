--[[
  xiyuan_attachment/init.lua - 附件预览服务

  提供附件预览、格式检测和转换功能
]]

local xiyuan_attachment = {
    version = "2.0.0",
}

local Viewer = require("xiyuan_attachment.viewer")

xiyuan_attachment.Viewer = Viewer

return xiyuan_attachment
