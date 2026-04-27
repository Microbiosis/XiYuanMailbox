-- @author Microbiosis
-- @description Luacheck configuration for Xiyuan Email Project (Lua 5.5)

-- Standard globals
std = "max"

-- Additional globals
globals = {
    "jit",           -- LuaJIT
    "_M",            -- Module table
    -- Test framework
    "describe",
    "it",
    "before_each",
    "after_each",
    "setup",
    "teardown",
    "assert",
    "spy",
    "mock",
    "stub",
    -- Project-specific classes
    "Attachment",
    "Buffer",
    "lfs",           -- LuaFileSystem
    "logger",        -- Logger global
}

-- Files to exclude
exclude_files = {
    "vendor/*",
    "third_party/*", 
    "Go_plus/*",
}

-- Define standard Lua 5.5+ functions
read_globals = {
    "load",
}
