--[[
    Calendar Storage Module - Persistence & State Management
    日历存储模块 - 持久化与状态管理

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Handles state management, persistence, and indexing for calendar data.
    处理日历数据的状态管理、持久化和索引。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
-- Load classes module / 加载类模块
local classes = require("xiyuan.core.calendar.calendar_classes")
local Event = classes.Event
local Calendar = classes.Calendar
-- Cross-platform module for OS detection / 跨平台操作系统检测模块
local platform = require("xiyuan.lib.utils.platform")
-- ============================================================================
-- Module Constants / 模块常量
-- ============================================================================
-- ============================================================================
-- Configuration & State / 配置与状态
-- ============================================================================
local config = {}
local state = {}
-- ============================================================================
-- Internal State Initialization / 内部状态初始化
-- ============================================================================
local function init_state()
end
-- ============================================================================
-- Configuration Management / 配置管理
-- ============================================================================
local function init_config(user_config)
    if user_config then
        for k, v in pairs(user_config) do
            config[k] = v
        end
    end
    return config
end
local function get_config()
    return config
end
-- ============================================================================
-- Storage Functions / 存储功能
-- ============================================================================
-- 获取存储数据
local function load_data(filepath)
    if not filepath then return nil end

    local success, result = pcall(function()
        local file = io.open(filepath, "r")
        if not file then return nil end

        local content = file:read("*a")
        file:close()

        if content and content ~= "" then
            return platform.json_decode(content)
        end
        return nil
    end)

    if success and result then
        return result
    end
    return nil
end
-- 保存存储数据
local function save_data(filepath, data)
    if not filepath then return false end

    local success, result = pcall(function()
        local content = platform.json_encode(data)
        if not content then return false end

        local file = io.open(filepath, "w")
        if not file then return false end

        file:write(content)
        file:close()
        return true
    end)

    return success and result
end
-- ============================================================================
-- Calendar Persistence / 日历持久化
-- ============================================================================
-- 加载日历数据
local function load_calendars_data(filepath)
    return load_data(filepath)
end
-- 保存日历数据
local function save_calendars_data(filepath, calendars)
    local data = {}
    for id, cal in pairs(calendars) do
        data[id] = cal:to_table()
    end
    return save_data(filepath, data)
end
-- 加载日历
local function load_calendars()
    pcall(function()
        local loaded = load_calendars_data(config.calendars_path)
        if not loaded then return end

        for id, cal_data in pairs(loaded) do
            state.calendars[id] = Calendar.new(cal_data)
        end
    end)
end
-- 保存日历
local function save_calendars()
    save_calendars_data(config.calendars_path, state.calendars)
end
-- ============================================================================
-- Event Persistence / 事件持久化
-- ============================================================================
-- 加载事件数据
local function load_events_data(filepath)
    return load_data(filepath)
end
-- 保存事件数据
local function save_events_data(filepath, events)
    local data = {}
    for id, evt in pairs(events) do
        data[id] = evt:to_table()
    end
    return save_data(filepath, data)
end
-- ============================================================================
-- Event Index Management / 事件索引管理
-- ============================================================================
local function get_date_key(timestamp)
    return os.date("%Y-%m-%d", timestamp)
end
-- 辅助函数：索引结束日期
local function index_end_date(event, date_key)
    local end_date_key = get_date_key(event.dtend)
    if end_date_key ~= date_key then
        if not state.event_index[end_date_key] then
            state.event_index[end_date_key] = {}
        end
        state.event_index[end_date_key][event.uid] = true
    end
end
local function index_event(event)
    local date_key = get_date_key(event.dtstart)
    if not state.event_index[date_key] then
        state.event_index[date_key] = {}
    end
    state.event_index[date_key][event.uid] = true

    -- Index end date if different day / 如果结束日期不同则索引
    if not event.all_day then
        index_end_date(event, date_key)
    end
end
local function unindex_event(event)
    for _, ids in pairs(state.event_index) do
        if ids[event.uid] then
            ids[event.uid] = nil
        end
    end
end
-- 加载事件
local function load_events()
    pcall(function()
        local loaded = load_events_data(config.events_path)
        if not loaded then return end

        for id, evt_data in pairs(loaded) do
            state.events[id] = Event.new(evt_data)
            index_event(state.events[id])
        end
    end)
end
-- 保存事件
local function save_events()
    save_events_data(config.events_path, state.events)
end
-- ============================================================================
-- Module Export / 模块导出
-- ============================================================================
local _M = {
    -- State management / 状态管理
    init_state = init_state,
    get_state = function() return state end,
    set_state = function(s) state = s end,

    -- Config management / 配置管理
    init_config = init_config,
    get_config = get_config,

    -- Persistence / 持久化
    load_calendars = load_calendars,
    save_calendars = save_calendars,
    load_events = load_events,
    save_events = save_events,
    load_data = load_data,
    save_data = save_data,

    -- Indexing / 索引
    index_event = index_event,
    unindex_event = unindex_event,
    get_date_key = get_date_key
}

return _M