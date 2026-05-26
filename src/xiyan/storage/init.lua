-- xiyan/storage/init.lua — 存储模块聚合垫片
local storage = {}

storage.Maildir = require("xiyan.storage.XiYuanMaildir")
-- Cache 通过 ext.storage 暴露
storage.Cache = ext and ext.storage or {}

package.loaded["xiyan.storage"] = storage

return storage
