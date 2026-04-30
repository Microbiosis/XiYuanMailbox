/**
 * @file xiyyuan.h
 * @brief XiYuan Mailbox C/C++ Extension Common Header
 *
 * XiYuan Mailbox - Secure, Modern, Beautiful Email Client
 */

#ifndef XIYUAN_H
#define XIYUAN_H

/* Standard library */
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <stdarg.h>
#include <errno.h>
#include <time.h>

/* Lua headers */
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>

/* Platform detection */
#ifdef _WIN32
    #define XIYUAN_PLATFORM_WINDOWS
    #define XIYUAN_PLATFORM_NAME "Windows"
    #define XIYUAN_PATH_SEP '\\'
    #define XIYUAN_PATH_SEP_STR "\\"
#else
    #define XIYUAN_PLATFORM_UNIX
    #define XIYUAN_PLATFORM_NAME "Unix"
    #define XIYUAN_PATH_SEP '/'
    #define XIYUAN_PATH_SEP_STR "/"
#endif

#ifdef __APPLE__
    #undef XIYUAN_PLATFORM_UNIX
    #define XIYUAN_PLATFORM_MACOS
    #define XIYUAN_PLATFORM_NAME "macOS"
#endif

#ifdef __linux__
    #undef XIYUAN_PLATFORM_UNIX
    #define XIYUAN_PLATFORM_LINUX
    #define XIYUAN_PLATFORM_NAME "Linux"
#endif

/* Compiler detection */
#ifdef __GNUC__
    #define XIYUAN_GCC __GNUC__
    #define XIYUAN_GCC_MINIMUM(major, minor) (__GNUC__ > (major) || (__GNUC__ == (major) && __GNUC_MINOR__ >= (minor)))
    #define XIYUAN_PRINTF_FORMAT(fmt_idx, first_arg) __attribute__((format(printf, fmt_idx, first_arg)))
#else
    #define XIYUAN_GCC 0
    #define XIYUAN_GCC_MINIMUM(major, minor) 0
    #define XIYUAN_PRINTF_FORMAT(fmt_idx, first_arg)
#endif

#ifdef _MSC_VER
    #define XIYUAN_MSVC _MSC_VER
#else
    #define XIYUAN_MSVC 0
#endif

/* Export macro */
#ifdef _WIN32
    #ifdef XIYUAN_EXPORTS
        #define XIYUAN_API __declspec(dllexport)
    #else
        #define XIYUAN_API __declspec(dllimport)
    #endif
#else
    #define XIYUAN_API __attribute__((visibility("default")))
#endif

/* XiYuan brand colors */
#define XIYUAN_COLOR_PRIMARY   0x194D7E  /* Xi Blue */
#define XIYUAN_COLOR_SECONDARY 0x2E8B8B /* Xi Cyan */
#define XIYUAN_COLOR_ACCENT    0xFF7F50  /* Xi Orange */
#define XIYUAN_COLOR_SUCCESS   0x3CB371  /* Xi Green */
#define XIYUAN_COLOR_WARNING   0xFFD700  /* Xi Yellow */
#define XIYUAN_COLOR_DANGER    0xDC143C  /* Xi Red */

/* Error codes (consistent with Lua layer) */
#define XIYUAN_ERR_OK           0
#define XIYUAN_ERR_SYS         -1000  /* System error */
#define XIYUAN_ERR_NET         -2000  /* Network error */
#define XIYUAN_ERR_PROT        -3000  /* Protocol error */
#define XIYUAN_ERR_STO         -4000  /* Storage error */
#define XIYUAN_ERR_AUTH        -5000  /* Auth error */
#define XIYUAN_ERR_CFG         -6000  /* Config error */
#define XIYUAN_ERR_VAL         -7000  /* Validation error */
#define XIYUAN_ERR_USR         -8000  /* User error */
#define XIYUAN_ERR_INT         -9000  /* Internal error */

/* Memory allocation */
#ifndef xiyuan_malloc
#define xiyuan_malloc(size) malloc(size)
#endif

#ifndef xiyuan_free
#define xiyuan_free(ptr) free(ptr)
#endif

#ifndef xiyuan_realloc
#define xiyuan_realloc(ptr, size) realloc(ptr, size)
#endif

/* String operations */
#define xiyuan_strdup strdup
#define xiyuan_strlen strlen
#define xiyuan_strcmp strcmp
#define xiyuan_strncmp strncmp
#define xiyuan_strcpy strcpy
#define xiyuan_strncpy strncpy
#define xiyuan_strcat strcat

/* Logging levels */
typedef enum {
    XIYUAN_LOG_TRACE = 0,
    XIYUAN_LOG_DEBUG = 1,
    XIYUAN_LOG_INFO  = 2,
    XIYUAN_LOG_WARN  = 3,
    XIYUAN_LOG_ERROR = 4,
    XIYUAN_LOG_FATAL = 5
} xiyuan_log_level_t;

/* Logging callback */
typedef void (*xiyuan_log_callback_t)(xiyuan_log_level_t level, const char *file, int line, const char *msg);

/* Log macros */
#define XIYUAN_TRACE(fmt, ...) xiyuan_log(XIYUAN_LOG_TRACE, __FILE__, __LINE__, fmt, ##__VA_ARGS__)
#define XIYUAN_DEBUG(fmt, ...) xiyuan_log(XIYUAN_LOG_DEBUG, __FILE__, __LINE__, fmt, ##__VA_ARGS__)
#define XIYUAN_INFO(fmt, ...)  xiyuan_log(XIYUAN_LOG_INFO,  __FILE__, __LINE__, fmt, ##__VA_ARGS__)
#define XIYUAN_WARN(fmt, ...)  xiyuan_log(XIYUAN_LOG_WARN,  __FILE__, __LINE__, fmt, ##__VA_ARGS__)
#define XIYUAN_ERROR(fmt, ...) xiyuan_log(XIYUAN_LOG_ERROR, __FILE__, __LINE__, fmt, ##__VA_ARGS__)
#define XIYUAN_FATAL(fmt, ...) xiyuan_log(XIYUAN_LOG_FATAL, __FILE__, __LINE__, fmt, ##__VA_ARGS__)

/* Lua state forward declaration */
struct lua_State;

/* Public API */
XIYUAN_API const char* xiyuan_version(void);
XIYUAN_API const char* xiyuan_platform(void);
XIYUAN_API void xiyuan_set_log_callback(xiyuan_log_callback_t callback);
XIYUAN_API void xiyuan_log(xiyuan_log_level_t level, const char *file, int line, const char *fmt, ...);

/* Lua helper functions */
XIYUAN_API int xiyuan_lua_push_error(struct lua_State *L, int err);
XIYUAN_API const char* xiyuan_lua_chkstring(struct lua_State *L, int idx);
XIYUAN_API int xiyuan_lua_chkboolean(struct lua_State *L, int idx);
XIYUAN_API double xiyuan_lua_chknumber(struct lua_State *L, int idx);
XIYUAN_API int xiyuan_lua_chkinteger(struct lua_State *L, int idx);

/* Lua state forward declaration */
struct lua_State;

/* String utilities */
XIYUAN_API char* xiyuan_trim(const char *str);
XIYUAN_API char* xiyuan_ltrim(const char *str);
XIYUAN_API char* xiyuan_rtrim(const char *str);
XIYUAN_API int xiyuan_starts_with(const char *str, const char *prefix);
XIYUAN_API int xiyuan_ends_with(const char *str, const char *suffix);

/* Encoding utilities */
XIYUAN_API char* xiyuan_utf8_to_ansi(const char *utf8);
XIYUAN_API char* xiyuan_ansi_to_utf8(const char *ansi);

/* Path utilities */
XIYUAN_API char* xiyuan_path_join(const char *dir, const char *file);
XIYUAN_API char* xiyuan_path_dirname(const char *path);
XIYUAN_API char* xiyuan_path_basename(const char *path);

#endif /* XIYUAN_H */
