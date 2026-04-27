--[[
    Dashboard Data Collection & Statistics
    仪表盘数据收集与统计
    Part of dashboard.lua split
]]
-- ============================================================================
-- Data Collection Functions / 数据收集函数
-- ============================================================================
--[[
    Collect data from all registered modules
    从所有已注册模块收集数据
    @param state table Internal state / 内部状态
    @param logger table Logger instance / 日志实例
    @return table Collected data / 收集的数据
]]
local function collect_all_data(state, _logger)
    local data = {
        modules = {},
        timestamp = os.time(),
        uptime = state.start_time and (os.time() - state.start_time) or 0
    }

    -- Collect data from each module / 从每个模块收集数据
    for module_name, info in pairs(state.modules) do
        if info.enabled and info.module then
            local module_data = {
                name = module_name,
                status = "unknown",
                data = {},
                error = nil
            }

            -- Try to get stats / 尝试获取统计
            local stats_ok, result = pcall(function()
                if info.module.get_stats then
                    return info.module.get_stats()
                elseif info.module.stats then
                    return info.module.stats()
                elseif info.module.get_status then
                    return info.module.get_status()
                else
                    return {}
                end
            end)

            if stats_ok then
                module_data.data = result
                module_data.status = "ok"
            else
                module_data.status = "error"
                module_data.error = tostring(result)
            end

            -- Try to get config / 尝试获取配置
            local config_ok, config_result = pcall(function()
                if info.module.get_config then
                    return info.module.get_config()
                else
                    return nil
                end
            end)

            if config_ok and config_result then
                module_data.config = config_result
            end

            table.insert(data.modules, module_data)
        end
    end

    -- Sort by priority / 按优先级排序
    table.sort(data.modules, function(a, b)
        local a_priority = state.modules[a.name] and state.modules[a.name].priority or 100
        local b_priority = state.modules[b.name] and state.modules[b.name].priority or 100
        return a_priority < b_priority
    end)

    return data
end
--[[
    Get summary statistics
    获取摘要统计
    @param state table Internal state / 内部状态
    @return table Summary stats / 摘要统计
]]
local function get_summary_stats(state)
    local total_modules = 0
    local healthy_modules = 0
    local degraded_modules = 0
    local error_modules = 0

    for _, info in pairs(state.modules) do
        if info.enabled then
            total_modules = total_modules + 1

            local success, result = pcall(function()
                if info.module.get_stats then
                    return info.module.get_stats()
                end
                return nil
            end)

            if success and result then
                healthy_modules = healthy_modules + 1
            else
                error_modules = error_modules + 1
            end
        end
    end

    return {
        total_modules = total_modules,
        healthy_modules = healthy_modules,
        degraded_modules = degraded_modules,
        error_modules = error_modules,
        health_score = total_modules > 0 and ((healthy_modules // total_modules) * 100) or 0
    }
end
-- ============================================================================
-- Export functions for other modules
-- 导出函数供其他模块使用
-- ============================================================================
return {
    collect_all_data = collect_all_data,
    get_summary_stats = get_summary_stats
}
