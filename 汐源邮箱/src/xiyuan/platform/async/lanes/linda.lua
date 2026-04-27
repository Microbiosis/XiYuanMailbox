--[[
    LuaLanes Linda 实现 - 线程间通信和数据共享
    Author: Microbiosis
    Version: 1.0.0
]]
local lanes_available, lanes = pcall(require, "lanes")
local _M = {}
-- 后备实现
local function noop_linda()
    return {
        set = function() end,
        get = function() return nil end,
        timed_get = function() return nil, nil end,
        send = function() end,
        recv = function() return nil, nil end,
        cancel = function() end,
        clear = function() end,
    }
end
if lanes_available then
    _M.linda = lanes.linda
    _M.new = lanes.linda
else
    _M.linda = noop_linda
    _M.new = noop_linda
end
-- Linda 包装器
function _M.wrapper(key_prefix)
    key_prefix = key_prefix or ""
    local linda = lanes_available and lanes.linda() or noop_linda()
    local prefix = key_prefix
    return {
        set = function(_, key, value)
            linda:set(prefix .. key, value)
        end,
        get = function(_, key)
            return linda:get(prefix .. key)
        end,
        send = function(_, key, value)
            local queue_key = prefix .. key .. "_queue"
            local queue = linda:get(queue_key) or {}
            table.insert(queue, value)
            linda:set(queue_key, queue)
            linda:send(key, true)
        end,
        recv = function(_, key, timeout)
            timeout = timeout or 0
            local queue_key = prefix .. key .. "_queue"
            local queue = linda:get(queue_key) or {}
            if #queue > 0 then
                return table.remove(queue, 1)
            end
            if timeout == 0 then
                return nil
            end
            local _, val = linda:timed_get(timeout, prefix .. key)
            return val
        end,
        broadcast = function(_, key, value)
            linda:send(key, value)
        end,
        wait_broadcast = function(_, key, timeout)
            local key_full = prefix .. key
            if timeout == 0 then
                return linda:get(key_full)
            end
            local _, val = linda:timed_get(timeout, key_full)
            return val
        end,
        incr = function(_, key, delta)
            delta = delta or 1
            local key_full = prefix .. key
            local new_value = (linda:get(key_full) or 0) + delta
            linda:set(key_full, new_value)
            return new_value
        end,
        decr = function(_, key, delta)
            delta = delta or 1
            local key_full = prefix .. key
            local new_value = (linda:get(key_full) or 0) - delta
            linda:set(key_full, new_value)
            return new_value
        end,
        clear = function()
            linda:clear()
        end,
        cancel = function(_, key)
            linda:cancel(key)
        end,
        get_linda = function()
            return linda
        end,
    }
end
-- 发布订阅系统
function _M.pubsub()
    local linda = lanes_available and lanes.linda() or noop_linda()
    local subscribers = {}
    local next_id = 1
    return {
        subscribe = function(_, topic)
            local sub_id = next_id
            next_id = next_id + 1
            local key = "topic_" .. topic
            subscribers[key] = subscribers[key] or {}
            subscribers[key][sub_id] = true
            return function()
                subscribers[key][sub_id] = nil
            end
        end,
        publish = function(_, topic, message)
            local key = "topic_" .. topic
            linda:send(key, {
                topic = topic,
                message = message,
                timestamp = os.time(),
            })
        end,
        recv = function(_, topic, timeout)
            local key = "topic_" .. topic
            local _, payload = linda:timed_get(timeout or -1, key)
            return payload and payload.message
        end,
        wait = function(_, timeout)
            local _, payload = linda:timed_get(timeout or -1)
            if payload then
                return payload.topic, payload.message
            end
            return nil, nil
        end,
        subscriber_count = function(_, topic)
            local key = "topic_" .. topic
            local count = 0
            for _ in pairs(subscribers[key] or {}) do
                count = count + 1
            end
            return count
        end,
    }
end
-- 计数器
function _M.counter(initial)
    initial = initial or 0
    local linda = lanes_available and lanes.linda() or noop_linda()
    linda:set("count", initial)
    return {
        value = function()
            return linda:get("count") or 0
        end,
        incr = function(_, delta)
            delta = delta or 1
            local new_value = (linda:get("count") or 0) + delta
            linda:set("count", new_value)
            return new_value
        end,
        decr = function(_, delta)
            delta = delta or 1
            local new_value = (linda:get("count") or 0) - delta
            linda:set("count", new_value)
            return new_value
        end,
        reset = function(_, value)
            linda:set("count", value or 0)
        end,
    }
end
-- 屏障
function _M.barrier(parties)
    local linda = lanes_available and lanes.linda() or noop_linda()
    linda:set("parties", parties)
    linda:set("arrived", 0)
    return {
        wait = function(_, timeout)
            local arrived = (linda:get("arrived") or 0) + 1
            linda:set("arrived", arrived)
            if arrived >= parties then
                linda:set("arrived", 0)
                linda:send("barrier_done", true)
                return true
            end
            linda:timed_get(timeout or -1, "barrier_done")
            return true
        end,
        reset = function()
            linda:set("arrived", 0)
        end,
    }
end
return _M
