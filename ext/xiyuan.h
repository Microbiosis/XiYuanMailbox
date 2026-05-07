--[[
xiyuan.h - XiYuan Mailbox C Extension Header

汐源邮箱 - 潮汐之源，连接无限

C 扩展公共头文件，提供常用宏、函数和类型定义。
]]

#ifndef XIYUAN_H
#define XIYUAN_H

#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>

#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
#include <stdint.h>
#include <inttypes.h>

/* Version */
#define XIYUAN_VERSION_MAJOR 3
#define XIYUAN_VERSION_MINOR 0
#define XIYUAN_VERSION_PATCH 0
#define XIYUAN_VERSION_STRING "3.0.0"

/* Platform detection */
#if defined(_WIN32) || defined(_WIN64)
    #define XIYUAN_PLATFORM_WINDOWS
#elif defined(__APPLE__) || defined(__MACH__)
    #define XIYUAN_PLATFORM_MACOS
#elif defined(__linux__)
    #if defined(__ANDROID__)
        #define XIYUAN_PLATFORM_ANDROID
    #else
        #define XIYUAN_PLATFORM_LINUX
    #endif
#elif defined(__unix__)
    #define XIYUAN_PLATFORM_UNIX
#endif

/* Architecture detection */
#if defined(__x86_64__) || defined(__amd64__) || defined(_M_X64) || defined(_M_AMD64)
    #define XIYUAN_ARCH_X86_64
    #define XIYUAN_ARCH_BITS 64
#elif defined(__i386__) || defined(__i486__) || defined(__i586__) || defined(__i686__) || defined(_M_IX86)
    #define XIYUAN_ARCH_X86
    #define XIYUAN_ARCH_BITS 32
#elif defined(__aarch64__) || defined(__arm64__) || defined(_M_ARM64)
    #define XIYUAN_ARCH_ARM64
    #define XIYUAN_ARCH_BITS 64
#elif defined(__arm__) || defined(__thumb__) || defined(_M_ARM)
    #define XIYUAN_ARCH_ARM32
    #define XIYUAN_ARCH_BITS 32
#elif defined(__riscv)
    #if __riscv_xlen == 64
        #define XIYUAN_ARCH_RISCV64
        #define XIYUAN_ARCH_BITS 64
    #else
        #define XIYUAN_ARCH_RISCV32
        #define XIYUAN_ARCH_BITS 32
    #endif
#endif

/* Compiler detection */
#if defined(__GNUC__)
    #define XIYUAN_GCC __GNUC__
    #define XIYUAN_GCC_MINOR __GNUC_MINOR__
#endif

#if defined(__clang__)
    #define XIYUAN_CLANG
#endif

#if defined(_MSC_VER)
    #define XIYUAN_MSVC
#endif

/* Endianness detection */
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
    #if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
        #define XIYUAN_LITTLE_ENDIAN
    #elif __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
        #define XIYUAN_BIG_ENDIAN
    #endif
#elif defined(_MSC_VER) || defined(XIYUAN_PLATFORM_WINDOWS)
    #define XIYUAN_LITTLE_ENDIAN
#elif defined(__arm__) || defined(__aarch64__)
    #if defined(__ARMEB__) || defined(__AARCH64EB__)
        #define XIYUAN_BIG_ENDIAN
    #else
        #define XIYUAN_LITTLE_ENDIAN
    #endif
#else
    #include <endian.h>
    #if __BYTE_ORDER == __LITTLE_ENDIAN
        #define XIYUAN_LITTLE_ENDIAN
    #elif __BYTE_ORDER == __BIG_ENDIAN
        #define XIYUAN_BIG_ENDIAN
    #endif
#endif

/* Export macros */
#ifdef XIYUAN_STATIC
    #define XIYUAN_API static
#else
    #ifdef _WIN32
        #define XIYUAN_API __declspec(dllexport)
    #else
        #define XIYUAN_API __attribute__((visibility("default")))
    #endif
#endif

/* Memory allocation */
#define XIYUAN_ALLOC(size) malloc(size)
#define XIYUAN_FREE(ptr) free(ptr)
#define XIYUAN_REALLOC(ptr, size) realloc(ptr, size)

/* String utilities */
char* xiyuan_strdup(const char* str);
char* xiyuan_strndup(const char* str, size_t n);
char* xiyuan_strjoin(const char* sep, ...);
int xiyuan_strendswith(const char* str, const char* suffix);
int xiyuan_strstartswith(const char* str, const char* prefix);
char* xiyuan_strtrim(char* str);
char* xiyuan_strrtrim(char* str);
char* xiyuan_strltrim(char* str);

/* Byte order conversion */
static inline uint16_t xiyuan_swap16(uint16_t v) {
    return (uint16_t)((v << 8) | (v >> 8));
}

static inline uint32_t xiyuan_swap32(uint32_t v) {
    return (v << 24) | ((v & 0xff00) << 8) | ((v & 0xff0000) >> 8) | (v >> 24);
}

static inline uint64_t xiyuan_swap64(uint64_t v) {
    return ((uint64_t)xiyuan_swap32((uint32_t)(v & 0xffffffff)) << 32) |
           (uint64_t)xiyuan_swap32((uint32_t)(v >> 32));
}

#ifdef XIYUAN_LITTLE_ENDIAN
static inline uint16_t xiyuan_htobe16(uint16_t v) { return xiyuan_swap16(v); }
static inline uint16_t xiyuan_htole16(uint16_t v) { return v; }
static inline uint32_t xiyuan_htobe32(uint32_t v) { return xiyuan_swap32(v); }
static inline uint32_t xiyuan_htole32(uint32_t v) { return v; }
static inline uint64_t xiyuan_htobe64(uint64_t v) { return xiyuan_swap64(v); }
static inline uint64_t xiyuan_htole64(uint64_t v) { return v; }
static inline uint16_t xiyuan_betoh16(uint16_t v) { return xiyuan_swap16(v); }
static inline uint16_t xiyuan_letoh16(uint16_t v) { return v; }
static inline uint32_t xiyuan_betoh32(uint32_t v) { return xiyuan_swap32(v); }
static inline uint32_t xiyuan_letoh32(uint32_t v) { return v; }
static inline uint64_t xiyuan_betoh64(uint64_t v) { return xiyuan_swap64(v); }
static inline uint64_t xiyuan_letoh64(uint64_t v) { return v; }
#else
static inline uint16_t xiyuan_htobe16(uint16_t v) { return v; }
static inline uint16_t xiyuan_htole16(uint16_t v) { return xiyuan_swap16(v); }
static inline uint32_t xiyuan_htobe32(uint32_t v) { return v; }
static inline uint32_t xiyuan_htole32(uint32_t v) { return xiyuan_swap32(v); }
static inline uint64_t xiyuan_htobe64(uint64_t v) { return v; }
static inline uint64_t xiyuan_htole64(uint64_t v) { return xiyuan_swap64(v); }
static inline uint16_t xiyuan_betoh16(uint16_t v) { return v; }
static inline uint16_t xiyuan_letoh16(uint16_t v) { return xiyuan_swap16(v); }
static inline uint32_t xiyuan_betoh32(uint32_t v) { return v; }
static inline uint32_t xiyuan_letoh32(uint32_t v) { return xiyuan_swap32(v); }
static inline uint64_t xiyuan_betoh64(uint64_t v) { return v; }
static inline uint64_t xiyuan_letoh64(uint64_t v) { return xiyuan_swap64(v); }
#endif

/* Error handling */
typedef enum {
    XIYUAN_OK = 0,
    XIYUAN_ERROR = -1,
    XIYUAN_ENOMEM = -2,
    XIYUAN_EINVAL = -3,
    XIYUAN_EIO = -4,
} xiyuan_error_t;

const char* xiyuan_error_string(int err);

/* Buffer */
typedef struct {
    char* data;
    size_t size;
    size_t capacity;
} xiyuan_buffer_t;

xiyuan_buffer_t* xiyuan_buffer_new(size_t initial_capacity);
void xiyuan_buffer_free(xiyuan_buffer_t* buf);
int xiyuan_buffer_append(xiyuan_buffer_t* buf, const char* data, size_t len);
int xiyuan_buffer_append_char(xiyuan_buffer_t* buf, char c);
int xiyuan_buffer_clear(xiyuan_buffer_t* buf);
char* xiyuan_buffer_release(xiyuan_buffer_t* buf);

/* Lua utilities */
void xiyuan_push_value(lua_State* L, int idx);
int xiyuan_get_field(lua_State* L, int idx, const char* field);
int xiyuan_set_field(lua_State* L, int idx, const char* field);
int xiyuan_new_metatable(lua_State* L, const char* name);
void xiyuan_set_methods(lua_State* L, const luaL_Reg* methods);
int xiyuan_new_userdata(lua_State* L, size_t size, const char* name);

/* Common patterns */
#define XIYUAN_CHECK_LUA(L, n) \
    if ((n) < 0 || (n) > lua_gettop(L)) { \
        return luaL_error((L), "invalid argument index: %d", (n)); \
    }

#define XIYUAN_RETURN_NIL(L) do { \
    lua_pushnil(L); \
    return 1; \
} while(0)

#define XIYUAN_RETURN_INT(L, val) do { \
    lua_pushinteger((L), (val)); \
    return 1; \
} while(0)

#define XIYUAN_RETURN_NUMBER(L, val) do { \
    lua_pushnumber((L), (val)); \
    return 1; \
} while(0)

#define XIYUAN_RETURN_BOOL(L, val) do { \
    lua_pushboolean((L), (val)); \
    return 1; \
} while(0)

#define XIYUAN_RETURN_STRING(L, val) do { \
    lua_pushstring((L), (val)); \
    return 1; \
} while(0)

#define XIYUAN_RETURN_LSTRING(L, val, len) do { \
    lua_pushlstring((L), (val), (len)); \
    return 1; \
} while(0)

#define XIYUAN_RETURN_ERROR(L, msg) do { \
    lua_pushnil(L); \
    lua_pushstring((L), (msg)); \
    return 2; \
} while(0)

#endif /* XIYUAN_H */
