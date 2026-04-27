--[[
    Trash Can & Soft Delete Module (Integrated)
    回收站与软删除模块（整合版）

    This is the main entry point that integrates all submodules:
    - trash_core: Constants, configuration, state, utilities
    - trash_operations: Core operations (delete, restore, list, etc.)
    - trash_async: Async cleanup management
    - trash_persistence: Save/load, config, shutdown

    这是整合所有子模块的主入口点
]]
-- ============================================================================
-- Import all submodules / 导入所有子模块
-- ============================================================================
local core = require("xiyuan.core.trash_core")
local ops = require("xiyuan.core.trash_operations")
local async_mod = require("xiyuan.core.trash_async")
local persist = require("xiyuan.core.trash_persistence")
-- ============================================================================
-- Unified Module Export / 统一模块导出
-- ============================================================================
local _M = core._M
-- Copy all functions from submodules / 从子模块复制所有函数
for k, v in pairs(ops) do
    if k ~= "_M" then _M[k] = v end
end
for k, v in pairs(async_mod) do
    if k ~= "_M" then _M[k] = v end
end
for k, v in pairs(persist) do
    if k ~= "_M" then _M[k] = v end
end
return _M
