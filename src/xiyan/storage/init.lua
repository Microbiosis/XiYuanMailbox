-- xiyan/storage/init.lua — 存储模块聚合
local storage = {}

storage.Maildir = require("maildir")
storage.Cache = require("db")

package.loaded["xiyan.storage"] = storage

return storage
