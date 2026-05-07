--[[
XiYuanGC.lua — Lua 5.5 增量式 Major GC 策略

Lua 5.5 将 Major GC（标记-清除）升级为完全增量式执行，消除了传统的 Stop-the-World
停顿。GC 参数通过统一参数化模型 collectgarbage("param", key, value) 控制。
]]

local XiYuanGC = {}
XiYuanGC.__index = XiYuanGC

-- 默认 GC 参数（针对邮件客户端优化）
local DEFAULTS = {
    mode = "incremental",    -- 增量模式：UI 线程友好，暂停可控
    pause = 110,             -- GC 周期启动阈值（分配量/上次收集量的百分比）
    stepmul = 300,           -- 步进倍率（越高越快，但也意味着更多的 GC 开销）
    idle_step = 10,          -- 空闲时每次 step 的 KB 数
    post_batch_step = 100,   -- 批量操作后 step 的 KB 数
    monitor_interval = 30,   -- 内存监控间隔（秒）
    memory_warn_mb = 200,    -- 内存警告阈值 (MB)
}

function XiYuanGC.new(options)
    local self = setmetatable({}, XiYuanGC)
    self._opts = {}
    for k, v in pairs(DEFAULTS) do
        self._opts[k] = options and options[k] ~= nil and options[k] or v
    end
    self._last_monitor = 0
    self._last_mem_kb = 0
    return self
end

--- 初始化 GC 策略（应用启动时调用一次）
function XiYuanGC:init()
    -- Lua 5.5 参数化 GC API
    pcall(collectgarbage, "param", "mode", "incremental")
    pcall(collectgarbage, "param", "stepmul", self._opts.stepmul)
    pcall(collectgarbage, "param", "pause", self._opts.pause)

    -- 启动后立即执行一次完整收集，清理初始化阶段的临时对象
    pcall(collectgarbage, "collect")

    self._last_mem_kb = self:memory_kb()
end

--- 空闲步进（在 UI 空闲时调用，例如事件循环空转期）
function XiYuanGC:idle_step()
    pcall(collectgarbage, "step", self._opts.idle_step)
end

--- 批量操作后步进（防止单次大规模内存积压）
function XiYuanGC:post_batch_step()
    pcall(collectgarbage, "step", self._opts.post_batch_step)
end

--- 重量操作后执行完整收集（如导入、索引重建之后）
function XiYuanGC:collect()
    pcall(collectgarbage, "collect")
    self._last_mem_kb = self:memory_kb()
end

--- 获取当前内存使用（KB）
function XiYuanGC:memory_kb()
    return collectgarbage and collectgarbage("count") or 0
end

--- 获取当前内存使用（MB，用于人类可读）
function XiYuanGC:memory_mb()
    return self:memory_kb() / 1024
end

--- 监控内存（定期调用，超出阈值时触发收集）
function XiYuanGC:monitor()
    local now = os.time()
    if now - self._last_monitor < self._opts.monitor_interval then
        return
    end
    self._last_monitor = now

    local mem_kb = self:memory_kb()
    local mem_mb = mem_kb / 1024

    if mem_mb > self._opts.memory_warn_mb then
        -- 超出警告阈值，触发一次增量步进
        pcall(collectgarbage, "step", 50)
    end

    self._last_mem_kb = mem_kb
    return mem_mb
end

--- 获取 GC 统计信息
function XiYuanGC:stats()
    return {
        mode = self._opts.mode,
        memory_kb = self:memory_kb(),
        memory_mb = self:memory_mb(),
        stepmul = self._opts.stepmul,
        pause = self._opts.pause,
    }
end

return XiYuanGC
