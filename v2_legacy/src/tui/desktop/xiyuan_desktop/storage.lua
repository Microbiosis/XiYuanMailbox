--[[
  xiyuan_desktop/storage.lua - Desktop 存储服务

  提供数据持久化、缓存管理
]]

local Storage = {}
Storage.__index = Storage

-- 创建存储
function Storage.new(config)
    local self = setmetatable({}, Storage)

    self.data_dir = config.data_dir or "~/.xiyuan/data"
    self.cache_dir = config.cache_dir or "~/.xiyuan/cache"
    self.config_file = self.data_dir .. "/config.lua"

    -- 确保目录存在
    self:_ensure_dirs()

    return self
end

-- 确保目录存在
function Storage:_ensure_dirs()
    os.execute("mkdir -p " .. self.data_dir)
    os.execute("mkdir -p " .. self.cache_dir)
end

-- 保存数据
function Storage:save(key, data)
    local path = self:_get_path(key)
    local dir = self:_get_dir(path)

    os.execute("mkdir -p " .. dir)

    local file, err = io.open(path, "w")
    if not file then
        return false, err
    end

    -- 序列化数据
    local serialized = self:_serialize(data)
    file:write(serialized)
    file:close()

    return true
end

-- 加载数据
function Storage:load(key)
    local path = self:_get_path(key)

    local file, err = io.open(path, "r")
    if not file then
        return nil
    end

    local content = file:read("*all")
    file:close()

    return self:_deserialize(content)
end

-- 删除数据
function Storage:delete(key)
    local path = self:_get_path(key)
    return os.execute("rm " .. path)
end

-- 检查是否存在
function Storage:exists(key)
    local path = self:_get_path(key)
    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

-- 获取路径
function Storage:_get_path(key)
    -- 扩展路径
    local dir = self.data_dir
    if dir:match("^~") then
        local home = os.getenv("HOME") or os.getenv("USERPROFILE") or ""
        dir = home .. dir:sub(2)
    end

    return dir .. "/" .. key
end

-- 获取目录
function Storage:_get_dir(path)
    return path:match("^(.+)/[^/]+$") or ""
end

-- 序列化
function Storage:_serialize(data)
    if type(data) == "string" then
        return string.format("%q", data)
    elseif type(data) == "number" or type(data) == "boolean" then
        return tostring(data)
    elseif type(data) == "table" then
        local parts = {}
        for k, v in pairs(data) do
            local key = type(k) == "string" and string.format("[%q]", k) or string.format("[%s]", k)
            table.insert(parts, key .. " = " .. self:_serialize(v))
        end
        return "{\n  " .. table.concat(parts, ",\n  ") .. "\n}"
    elseif data == nil then
        return "nil"
    else
        return "nil"
    end
end

-- 反序列化
function Storage:_deserialize(content)
    if not content or #content == 0 then
        return nil
    end

    local chunk, err = load("return " .. content)
    if chunk then
        local ok, result = pcall(chunk)
        if ok then
            return result
        end
    end

    return nil
end

-- 缓存操作
function Storage:cache(key, data, ttl)
    if data == nil then
        return self:_get_cache(key)
    end

    local cache_data = {
        data = data,
        expires = ttl and (os.time() + ttl) or nil,
    }

    return self:save("cache/" .. key, cache_data)
end

function Storage:_get_cache(key)
    local cache_data = self:load("cache/" .. key)
    if not cache_data then
        return nil
    end

    -- 检查过期
    if cache_data.expires and os.time() > cache_data.expires then
        self:delete("cache/" .. key)
        return nil
    end

    return cache_data.data
end

-- 清除缓存
function Storage:clear_cache()
    os.execute("rm -rf " .. self.cache_dir .. "/*")
end

-- 保存配置
function Storage:save_config(config)
    return self:save("config.lua", config)
end

-- 加载配置
function Storage:load_config()
    return self:load("config.lua") or self:_get_default_config()
end

-- 默认配置
function Storage:_get_default_config()
    return {
        theme = "proton",
        language = "zh_CN",
        ui = {
            show_toolbar = true,
            show_statusbar = true,
            show_sidebar = true,
        },
        accounts = {},
        shortcuts = {},
    }
end

-- 列出所有键
function Storage:keys(pattern)
    local keys = {}
    local handle = io.popen("find " .. self.data_dir .. " -type f 2>/dev/null")

    if handle then
        for line in handle:lines() do
            local key = line:gsub(self.data_dir .. "/", ""):gsub("/$", "")
            if not pattern or key:match(pattern) then
                table.insert(keys, key)
            end
        end
        handle:close()
    end

    return keys
end

return Storage
