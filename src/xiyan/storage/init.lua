-- xiyan/storage/init.lua — 存储模块聚合
local storage = {}

storage.Maildir = require("ext.bindings.maildir")
storage.Cache = require("ext.bindings.db")

package.loaded["xiyan.storage"] = storage

return storage
