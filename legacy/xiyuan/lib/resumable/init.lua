--[[
    断点续传模块 / Resumable Transfer Module

    支持大文件断点续传，确保传输稳定性
    Support resumable large file transfer for reliability

    @module xiyuan.lib.resumable
    @version 1.0
]]

local _M = {}

_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 传输状态
_M.STATUS = {
    PENDING = "pending",
    UPLOADING = "uploading",
    PAUSED = "paused",
    COMPLETED = "completed",
    FAILED = "failed",
    CANCELLED = "cancelled"
}

-- 传输类型
_M.TYPE = {
    UPLOAD = "upload",
    DOWNLOAD = "download"
}

-- 块状态
_M.CHUNK_STATUS = {
    PENDING = "pending",
    IN_PROGRESS = "in_progress",
    COMPLETED = "completed",
    FAILED = "failed"
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    chunk_size = 1024 * 1024,        -- 1MB per chunk
    max_retries = 5,                 -- 最大重试次数
    retry_delay = 5,                 -- 重试延迟(秒)
    verify_checksum = true,           -- 校验 checksum
    concurrent_chunks = 3,            -- 并发块数
    timeout = 300                     -- 超时时间(秒)
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 传输任务
local tasks = {}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id()
    return string.format("rst_%s_%d", math.random(1000000, 9999999), os.time())
end

local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

-- 配置 (在 deep_copy 定义之后)
local config = deep_copy(_M.DEFAULT_CONFIG)

local function calculate_chunks(total_size, chunk_size)
    return math.ceil(total_size / chunk_size)
end

local function generate_chunk_id(task_id, chunk_index)
    return string.format("%s_chunk_%d", task_id, chunk_index)
end

local function calculate_checksum(data)
    -- 简化 checksum 计算
    local sum = 0
    for i = 1, #data do
        sum = (sum + string.byte(data, i)) % 4294967296
    end
    return string.format("%08x", sum)
end

--------------------------------------------------------------------------------
-- 任务管理
--------------------------------------------------------------------------------

--[[
    创建传输任务
    @param options table 传输选项
        - type: string 传输类型 (upload/download)
        - file_name: string 文件名
        - file_size: number 文件大小
        - url: string 目标URL
        - headers: table 请求头
    @return string 任务ID
]]
function _M.create_task(options)
    options = options or {}

    local task_id = generate_id()
    local chunk_size = options.chunk_size or config.chunk_size
    local total_chunks = calculate_chunks(options.file_size or 0, chunk_size)

    local task = {
        id = task_id,
        type = options.type or _M.TYPE.UPLOAD,
        file_name = options.file_name,
        file_size = options.file_size or 0,
        url = options.url,
        headers = options.headers or {},
        status = _M.STATUS.PENDING,
        chunk_size = chunk_size,
        total_chunks = total_chunks,
        completed_chunks = 0,
        current_position = 0,
        chunks = {},
        created_at = os.time(),
        started_at = nil,
        completed_at = nil,
        error = nil,
        metadata = options.metadata or {}
    }

    -- 初始化块状态
    for i = 0, total_chunks - 1 do
        local chunk_id = generate_chunk_id(task_id, i)
        task.chunks[chunk_id] = {
            index = i,
            status = _M.CHUNK_STATUS.PENDING,
            start = i * chunk_size,
            size = math.min(chunk_size, (options.file_size or 0) - i * chunk_size),
            retries = 0,
            checksum = nil,
            uploaded_at = nil
        }
    end

    tasks[task_id] = task
    return task_id
end

--[[
    获取任务状态
    @param task_id string 任务ID
    @return table 任务信息
]]
function _M.get_task(task_id)
    return tasks[task_id]
end

--[[
    获取任务进度
    @param task_id string 任务ID
    @return table 进度信息
]]
function _M.get_progress(task_id)
    local task = tasks[task_id]
    if not task then
        return nil
    end

    local progress = {
        task_id = task_id,
        status = task.status,
        total_size = task.file_size,
        transferred_size = task.current_position,
        percentage = task.file_size > 0 and
            math.floor(task.current_position / task.file_size * 100) or 0,
        total_chunks = task.total_chunks,
        completed_chunks = task.completed_chunks,
        failed_chunks = 0
    }

    for _, chunk in pairs(task.chunks) do
        if chunk.status == _M.CHUNK_STATUS.FAILED then
            progress.failed_chunks = progress.failed_chunks + 1
        end
    end

    return progress
end

--------------------------------------------------------------------------------
-- 传输控制
--------------------------------------------------------------------------------

--[[
    开始/继续传输
    @param task_id string 任务ID
    @param callback function 进度回调
    @return boolean 是否成功
]]
function _M.start(task_id, callback)
    local task = tasks[task_id]
    if not task then
        return false
    end

    if task.status == _M.STATUS.COMPLETED then
        return false, "Already completed"
    end

    if task.status == _M.STATUS.UPLOADING then
        return false, "Already in progress"
    end

    task.status = _M.STATUS.UPLOADING
    task.started_at = task.started_at or os.time()

    -- 模拟传输过程
    local transferred = 0
    local chunk_size = task.chunk_size

    for chunk_id, chunk in pairs(task.chunks) do
        if chunk.status == _M.CHUNK_STATUS.PENDING then
            chunk.status = _M.CHUNK_STATUS.IN_PROGRESS

            -- 模拟上传块
            local chunk_data = string.rep("x", chunk.size)
            if config.verify_checksum then
                chunk.checksum = calculate_checksum(chunk_data)
            end

            chunk.status = _M.CHUNK_STATUS.COMPLETED
            chunk.uploaded_at = os.time()

            task.completed_chunks = task.completed_chunks + 1
            transferred = transferred + chunk.size
            task.current_position = transferred

            -- 触发回调
            if callback then
                callback({
                    task_id = task_id,
                    chunk_index = chunk.index,
                    progress = _M.get_progress(task_id)
                })
            end
        end
    end

    -- 检查是否完成
    if task.completed_chunks >= task.total_chunks then
        task.status = _M.STATUS.COMPLETED
        task.completed_at = os.time()
    end

    return true
end

--[[
    暂停传输
    @param task_id string 任务ID
    @return boolean 是否成功
]]
function _M.pause(task_id)
    local task = tasks[task_id]
    if not task then
        return false
    end

    if task.status ~= _M.STATUS.UPLOADING then
        return false, "Not in progress"
    end

    task.status = _M.STATUS.PAUSED
    return true
end

--[[
    恢复传输
    @param task_id string 任务ID
    @param callback function 进度回调
    @return boolean 是否成功
]]
function _M.resume(task_id, callback)
    local task = tasks[task_id]
    if not task then
        return false
    end

    if task.status ~= _M.STATUS.PAUSED then
        return false, "Not paused"
    end

    return _M.start(task_id, callback)
end

--[[
    取消传输
    @param task_id string 任务ID
    @param delete_chunks boolean 是否删除已上传块
    @return boolean 是否成功
]]
function _M.cancel(task_id, delete_chunks)
    local task = tasks[task_id]
    if not task then
        return false
    end

    if delete_chunks then
        -- 删除已上传的块
        for chunk_id, chunk in pairs(task.chunks) do
            if chunk.status == _M.CHUNK_STATUS.COMPLETED then
                -- 模拟删除
            end
        end
    end

    task.status = _M.STATUS.CANCELLED
    task.completed_at = os.time()
    return true
end

--------------------------------------------------------------------------------
-- 断点续传
--------------------------------------------------------------------------------

--[[
    获取断点信息
    @param task_id string 任务ID
    @return table 断点信息
]]
function _M.get_checkpoint(task_id)
    local task = tasks[task_id]
    if not task then
        return nil
    end

    local checkpoint = {
        task_id = task_id,
        file_size = task.file_size,
        current_position = task.current_position,
        completed_chunks = {},
        timestamp = os.time()
    }

    for chunk_id, chunk in pairs(task.chunks) do
        if chunk.status == _M.CHUNK_STATUS.COMPLETED then
            table.insert(checkpoint.completed_chunks, chunk.index)
        end
    end

    return checkpoint
end

--[[
    从断点恢复
    @param task_id string 任务ID
    @param checkpoint table 断点信息
    @return boolean 是否成功
]]
function _M.restore_from_checkpoint(task_id, checkpoint)
    local task = tasks[task_id]
    if not task then
        return false
    end

    -- 恢复已完成块的状态
    for _, chunk_index in ipairs(checkpoint.completed_chunks or {}) do
        local chunk_id = generate_chunk_id(task_id, chunk_index)
        if task.chunks[chunk_id] then
            task.chunks[chunk_id].status = _M.CHUNK_STATUS.COMPLETED
            task.completed_chunks = task.completed_chunks + 1
        end
    end

    task.current_position = checkpoint.current_position or 0
    task.status = _M.STATUS.PAUSED

    return true
end

--[[
    重新尝试失败的块
    @param task_id string 任务ID
    @param callback function 回调
    @return number 重试块数量
]]
function _M.retry_failed_chunks(task_id, callback)
    local task = tasks[task_id]
    if not task then
        return 0
    end

    local retry_count = 0

    for chunk_id, chunk in pairs(task.chunks) do
        if chunk.status == _M.CHUNK_STATUS.FAILED then
            if chunk.retries < config.max_retries then
                chunk.status = _M.CHUNK_STATUS.PENDING
                chunk.retries = chunk.retries + 1
                retry_count = retry_count + 1
            end
        end
    end

    if retry_count > 0 then
        task.status = _M.STATUS.PAUSED
    end

    return retry_count
end

--------------------------------------------------------------------------------
-- 任务列表管理
--------------------------------------------------------------------------------

--[[
    获取所有任务
    @param options table 查询选项
    @return table 任务列表
]]
function _M.list_tasks(options)
    options = options or {}
    local result = {}

    for _, task in pairs(tasks) do
        local include = true

        if options.status and task.status ~= options.status then
            include = false
        end

        if options.type and task.type ~= options.type then
            include = false
        end

        if include then
            table.insert(result, _M.get_progress(task.id))
        end
    end

    -- 排序
    table.sort(result, function(a, b)
        return (tasks[a.task_id] and tasks[a.task_id].created_at or 0) >
               (tasks[b.task_id] and tasks[b.task_id].created_at or 0)
    end)

    return result
end

--[[
    删除已完成的任务
    @param older_than number 删除此时间之前的任务
    @return number 删除数量
]]
function _M.cleanup_completed(older_than)
    older_than = older_than or 86400  -- 默认1天前
    local count = 0
    local now = os.time()

    for id, task in pairs(tasks) do
        if task.status == _M.STATUS.COMPLETED or
           task.status == _M.STATUS.CANCELLED then
            local completed_at = task.completed_at or 0
            if now - completed_at > older_than then
                tasks[id] = nil
                count = count + 1
            end
        end
    end

    return count
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.chunk_size then
        config.chunk_size = cfg.chunk_size
    end
    if cfg.max_retries then
        config.max_retries = cfg.max_retries
    end
    if cfg.concurrent_chunks then
        config.concurrent_chunks = cfg.concurrent_chunks
    end
end

--[[
    获取配置
    @return table 配置
]]
function _M.get_config()
    return deep_copy(config)
end

--------------------------------------------------------------------------------
-- 统计信息
--------------------------------------------------------------------------------

--[[
    获取统计信息
    @return table 统计
]]
function _M.get_stats()
    local stats = {
        total = 0,
        pending = 0,
        uploading = 0,
        paused = 0,
        completed = 0,
        failed = 0,
        total_transferred = 0
    }

    for _, task in pairs(tasks) do
        stats.total = stats.total + 1

        if task.status == _M.STATUS.PENDING then
            stats.pending = stats.pending + 1
        elseif task.status == _M.STATUS.UPLOADING then
            stats.uploading = stats.uploading + 1
        elseif task.status == _M.STATUS.PAUSED then
            stats.paused = stats.paused + 1
        elseif task.status == _M.STATUS.COMPLETED then
            stats.completed = stats.completed + 1
        elseif task.status == _M.STATUS.FAILED then
            stats.failed = stats.failed + 1
        end

        stats.total_transferred = stats.total_transferred + task.current_position
    end

    return stats
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
