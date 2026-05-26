-- xiyan/service/init.lua — 服务模块聚合垫片
local service = {}

service.Filter = require("xiyan.service.XiYuanFilter")
service.Account = require("xiyan.service.XiYuanAccount")
service.BatchOp = require("xiyan.service.XiYuanBatchOp")
service.Scheduler = require("xiyan.service.XiYuanScheduler")
service.Queue = require("xiyan.service.XiYuanQueue")
service.Sync = require("xiyan.service.XiYuanSync")
-- Thread 无 Rust 等价物
service.Thread = {}

package.loaded["xiyan.service"] = service

return service
