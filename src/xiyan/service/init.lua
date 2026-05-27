-- xiyan/service/init.lua — 服务模块聚合垫片
local service = {}

service.Filter = require("ext.bindings.rule")
service.Account = require("ext.bindings.mail")
service.BatchOp = {}
service.Scheduler = {}
service.Queue = require("ext.bindings.offline")
service.Sync = require("ext.bindings.offline")
-- Thread 无 Rust 等价物
service.Thread = {}

package.loaded["xiyan.service"] = service

return service
