-- index.lua — 插件 API 统一入口
--
-- 聚合所有子 API，提供基于权限的安全访问层。
-- 插件通过 require("xiyan.plugin.api") 获取 API 对象，
-- 调用时自动检查 _XIYUAN_PLUGIN_PERMISSIONS 中的权限。

return {
    permissions = require("xiyan.plugin.api.permissions"),
    mail = require("xiyan.plugin.api.mail"),
    account = require("xiyan.plugin.api.account"),
    folder = require("xiyan.plugin.api.folder"),
    ai = require("xiyan.plugin.api.ai"),
}
