-- XiYuanConfig.lua — 垫片 → ext.config
return ext and ext.config or {
    get = function() return nil end,
    set = function() return false end,
    has = function() return false end,
    delete = function() return false end,
    save = function() return false end,
    load_file = function() return false end,
    reset = function() return false end,
    is_dirty = function() return false end,
}
