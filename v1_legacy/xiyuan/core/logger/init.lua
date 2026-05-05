--- 日志模块入口
local M = require("xiyuan.core.logger.logger_core")

-- 提供 init 兼容接口
function M.init(level)
    M.current_level = level or "INFO"
end

return M
