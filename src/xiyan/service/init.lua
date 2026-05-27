-- xiyan/service/init.lua — 服务模块聚合垫片
local service = {}

service.Filter = require("rule")
service.Account = require("mail")
service.BatchOp = {}
service.Scheduler = {}
service.Queue = require("offline")
service.Sync = require("offline")
-- Thread 无 Rust 等价物
service.Thread = {}

package.loaded["xiyan.service"] = service

return service
