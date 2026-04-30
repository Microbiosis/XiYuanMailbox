--[[
    xiyuan_cache - 汐源缓存模块
]]

local Cache = {}

function Cache.new(options)
    local self = {
        max_size = options and options.max_size or 1000,
        ttl = options and options.ttl or 3600,  -- 1小时默认
        data = {},
        timestamps = {},
    }
    return setmetatable(self, { __index = Cache })
end

function Cache:set(key, value, ttl)
    self.data[key] = value
    self.timestamps[key] = os.time()
    if ttl then
        self.timestamps[key] = os.time() - (self.ttl - ttl)
    end
end

function Cache:get(key)
    local ts = self.timestamps[key]
    if not ts then return nil end
    if os.time() - ts > self.ttl then
        self.data[key] = nil
        self.timestamps[key] = nil
        return nil
    end
    return self.data[key]
end

function Cache:has(key)
    return self:get(key) ~= nil
end

function Cache:delete(key)
    self.data[key] = nil
    self.timestamps[key] = nil
end

function Cache:clear()
    self.data = {}
    self.timestamps = {}
end

return Cache
