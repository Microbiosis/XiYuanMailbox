/**
 * @file xiyuan.h
 * @brief 汐源邮箱 C/C++ 扩展公共头文件
 *
 * 「汐之渊深，源之流长」—— 汐源邮箱，让每一封邮件都找到归宿
 */

#ifndef XIYUAN_H
#define XIYUAN_H

#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>

#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>

/* 版本信息 */
#define XIYUAN_VERSION_MAJOR 2
#define XIYUAN_VERSION_MINOR 0
#define XIYUAN_VERSION_PATCH 0
#define XIYUAN_VERSION_STRING "2.0.0"

/* 平台检测 */
#ifdef _WIN32
    #define XIYUAN_PLATFORM_WINDOWS
    #define XIYUAN_PLATFORM_NAME "Windows"
#elif defined(__APPLE__)
    #define XIYUAN_PLATFORM_MACOS
    #define XIYUAN_PLATFORM_NAME "macOS"
#elif defined(__linux__)
    #define XIYUAN_PLATFORM_LINUX
    #define XIYUAN_PLATFORM_NAME "Linux"
#else
    #define XIYUAN_PLATFORM_UNKNOWN
    #define XIYUAN_PLATFORM_NAME "Unknown"
#endif

/* 编译器检测 */
#ifdef __GNUC__
    #define XIYUAN_GCC __GNUC__
    #define XIYUAN_GCC_MINIMUM(major, minor) (__GNUC__ > (major) || (__GNUC__ == (major) && __GNUC_MINOR__ >= (minor)))
#else
    #define XIYUAN_GCC 0
    #define XIYUAN_GCC_MINIMUM(major, minor) 0
#endif

#ifdef _MSC_VER
    #define XIYUAN_MSVC _MSC_VER
#else
    #define XIYUAN_MSVC 0
#endif

/* 导出宏 */
#ifdef XIYUAN_EXPORTS
    #define XIYUAN_API __declspec(dllexport)
#else
    #define XIYUAN_API __declspec(dllimport)
#endif

/* 汐源品牌色定义 */
#define XIYUAN_COLOR_PRIMARY   0x194D7E  /* 汐蓝 */
#define XIYUAN_COLOR_SECONDARY 0x2E8B8B /* 汐青 */
#define XIYUAN_COLOR_ACCENT    0xFF7F50  /* 汐橙 */
#define XIYUAN_COLOR_SUCCESS   0x3CB371  /* 汐绿 */
#define XIYUAN_COLOR_WARNING   0xFFD700  /* 汐黄 */
#define XIYUAN_COLOR_DANGER    0xDC143C  /* 汐红 */

/* 错误码定义（与 Lua 层保持一致） */
#define XIYUAN_ERR_OK           0
#define XIYUAN_ERR_SYS         -1000  /* 系统错误 */
#define XIYUAN_ERR_NET         -2000  /* 网络错误 */
#define XIYUAN_ERR_PROT        -3000  /* 协议错误 */
#define XIYUAN_ERR_STO         -4000  /* 存储错误 */
#define XIYUAN_ERR_AUTH        -5000  /* 认证错误 */
#define XIYUAN_ERR_CFG         -6000  /* 配置错误 */
#define XIYUAN_ERR_VAL         -7000  /* 验证错误 */
#define XIYUAN_ERR_USR         -8000  /* 用户错误 */
#define XIYUAN_ERR_INT         -9000  /* 内部错误 */

/* 内存分配 */
#ifndef xiyuan_malloc
#define xiyuan_malloc(size) malloc(size)
#endif

#ifndef xiyuan_free
#define xiyuan_free(ptr) free(ptr)
#endif

#ifndef xiyuan_realloc
#define xiyuan_realloc(ptr, size) realloc(ptr, size)
#endif

/* 字符串操作 */
#define xiyuan_strdup strdup
#define xiyuan_strndup strndup
#define xiyuan_strlen strlen
#define xiyuan_strcmp strcmp
#define xiyuan_strncmp strncmp
#define xiyuan_strcpy strcpy
#define xiyuan_strncpy strncpy
#define xiyuan_strcat strcat
#define xiyuan_strncat strncat

/* 汐源日志级别 */
typedef enum {
    XIYUAN_LOG_TRACE = 0,
    XIYUAN_LOG_DEBUG = 1,
    XIYUAN_LOG_INFO  = 2,
    XIYUAN_LOG_WARN  = 3,
    XIYUAN_LOG_ERROR = 4,
    XIYUAN_LOG_FATAL = 5
} xiyuan_log_level_t;

/* 汐源日志回调 */
typedef void (*xiyuan_log_callback_t)(xiyuan_log_level_t level, const char *file, int line, const char *msg);

/* 公共 API */
XIYUAN_API const char* xiyuan_version(void);
XIYUAN_API const char* xiyuan_platform(void);
XIYUAN_API void xiyuan_set_log_callback(xiyuan_log_callback_t callback);
XIYUAN_API void xiyuan_log(xiyuan_log_level_t level, const char *file, int line, const char *fmt, ...);

/* Lua 辅助函数 */
XIYUAN_API int xiyuan_lua_push_error(lua_State *L, int err);
XIYUAN_API int xiyuan_lua_chkstring(lua_State *L, int idx);
XIYUAN_API int xiyuan_lua_chkboolean(lua_State *L, int idx);
XIYUAN_API int xiyuan_lua_chknumber(lua_State *L, int idx);
XIYUAN_API int xiyuan_lua_chkinteger(lua_State *L, int idx);

/* 字符串辅助 */
XIYUAN_API char* xiyuan_trim(const char *str);
XIYUAN_API char* xiyuan_ltrim(const char *str);
XIYUAN_API char* xiyuan_rtrim(const char *str);
XIYUAN_API int xiyuan_starts_with(const char *str, const char *prefix);
XIYUAN_API int xiyuan_ends_with(const char *str, const char *suffix);

/* 编码转换 */
XIYUAN_API char* xiyuan_utf8_to_ansi(const char *utf8);
XIYUAN_API char* xiyuan_ansi_to_utf8(const char *ansi);

/* 宏定义 */
#define xiyuan_new(T) ((T*)xiyuan_malloc(sizeof(T)))
#define xiyuan_delete(ptr) do { if(ptr) xiyuan_free(ptr); } while(0)

/* 日志宏 */
#define XIYUAN_TRACE(msg, ...) xiyuan_log(XIYUAN_LOG_TRACE, __FILE__, __LINE__, msg, ##__VA_ARGS__)
#define XIYUAN_DEBUG(msg, ...) xiyuan_log(XIYUAN_LOG_DEBUG, __FILE__, __LINE__, msg, ##__VA_ARGS__)
#define XIYUAN_INFO(msg, ...)  xiyuan_log(XIYUAN_LOG_INFO,  __FILE__, __LINE__, msg, ##__VA_ARGS__)
#define XIYUAN_WARN(msg, ...)  xiyuan_log(XIYUAN_LOG_WARN,  __FILE__, __LINE__, msg, ##__VA_ARGS__)
#define XIYUAN_ERROR(msg, ...) xiyuan_log(XIYUAN_LOG_ERROR, __FILE__, __LINE__, msg, ##__VA_ARGS__)
#define XIYUAN_FATAL(msg, ...) xiyuan_log(XIYUAN_LOG_FATAL, __FILE__, __LINE__, msg, ##__VA_ARGS__)

#endif /* XIYUAN_H */
