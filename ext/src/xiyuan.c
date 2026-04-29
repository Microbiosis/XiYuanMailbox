/**
 * @file xiyuan.c
 * @brief 汐源邮箱 C/C++ 扩展公共实现
 */

#include "xiyuan.h"
#include <stdarg.h>
#include <stdio.h>
#include <ctype.h>

/* 全局日志回调 */
static xiyuan_log_callback_t g_log_callback = NULL;

/**
 * @brief 获取汐源版本号
 */
const char* xiyuan_version(void) {
    return XIYUAN_VERSION_STRING;
}

/**
 * @brief 获取平台名称
 */
const char* xiyuan_platform(void) {
    return XIYUAN_PLATFORM_NAME;
}

/**
 * @brief 设置日志回调
 */
void xiyuan_set_log_callback(xiyuan_log_callback_t callback) {
    g_log_callback = callback;
}

/**
 * @brief 输出日志
 */
void xiyuan_log(xiyuan_log_level_t level, const char *file, int line, const char *fmt, ...) {
    char msg[1024];
    va_list ap;

    va_start(ap, fmt);
    vsnprintf(msg, sizeof(msg), fmt, ap);
    va_end(ap);

    if (g_log_callback) {
        g_log_callback(level, file, line, msg);
    } else {
        const char *level_str[] = {
            "TRACE", "DEBUG", "INFO", "WARN", "ERROR", "FATAL"
        };
        fprintf(stderr, "[%s] %s:%d: %s\n", level_str[level], file, line, msg);
    }
}

/**
 * @brief 推送错误到 Lua
 */
int xiyuan_lua_push_error(lua_State *L, int err) {
    lua_pushnil(L);

    switch (err) {
        case XIYUAN_ERR_SYS:
            lua_pushstring(L, strerror(errno));
            break;
        default:
            lua_pushfstring(L, "error code: %d", err);
            break;
    }

    return 2;
}

/**
 * @brief 检查字符串参数
 */
int xiyuan_lua_chkstring(lua_State *L, int idx) {
    if (lua_isstring(L, idx)) {
        return 1;
    }
    luaL_typerror(L, idx, "string");
    return 0;
}

/**
 * @brief 检查布尔参数
 */
int xiyuan_lua_chkboolean(lua_State *L, int idx) {
    if (lua_isboolean(L, idx) || lua_isnil(L, idx)) {
        return 1;
    }
    luaL_typerror(L, idx, "boolean");
    return 0;
}

/**
 * @brief 检查数字参数
 */
int xiyuan_lua_chknumber(lua_State *L, int idx) {
    if (lua_isnumber(L, idx)) {
        return 1;
    }
    luaL_typerror(L, idx, "number");
    return 0;
}

/**
 * @brief 检查整数参数
 */
int xiyuan_lua_chkinteger(lua_State *L, int idx) {
    if (lua_isinteger(L, idx)) {
        return 1;
    }
    luaL_typerror(L, idx, "integer");
    return 0;
}

/* ==================== 字符串辅助 ==================== */

/**
 * @brief 去除两端空白
 */
char* xiyuan_trim(const char *str) {
    return xiyuan_rtrim(xiyuan_ltrim(str));
}

/**
 * @brief 去除左端空白
 */
char* xiyuan_ltrim(const char *str) {
    const char *p = str;
    while (*p && isspace((unsigned char)*p)) p++;
    return xiyuan_strdup(p);
}

/**
 * @brief 去除右端空白
 */
char* xiyuan_rtrim(const char *str) {
    char *p = xiyuan_strdup(str);
    size_t len = xiyuan_strlen(p);
    while (len > 0 && isspace((unsigned char)p[len - 1])) {
        p[--len] = '\0';
    }
    return p;
}

/**
 * @brief 检查是否以指定前缀开头
 */
int xiyuan_starts_with(const char *str, const char *prefix) {
    if (!str || !prefix) return 0;
    size_t len = xiyuan_strlen(prefix);
    if (xiyuan_strlen(str) < len) return 0;
    return xiyuan_strncmp(str, prefix, len) == 0;
}

/**
 * @brief 检查是否以指定后缀结尾
 */
int xiyuan_ends_with(const char *str, const char *suffix) {
    if (!str || !suffix) return 0;
    size_t len_str = xiyuan_strlen(str);
    size_t len_suffix = xiyuan_strlen(suffix);
    if (len_str < len_suffix) return 0;
    return xiyuan_strcmp(str + len_str - len_suffix, suffix) == 0;
}

/* ==================== 编码转换 ==================== */

/**
 * @brief UTF-8 转 ANSI (GBK/GB2312)
 */
char* xiyuan_utf8_to_ansi(const char *utf8) {
    if (!utf8) return NULL;

#ifdef XIYUAN_PLATFORM_WINDOWS
    /* Windows 平台使用 MultiByteToWideChar + WideCharToMultiByte */
    int wide_len = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, NULL, 0);
    if (wide_len == 0) return xiyuan_strdup(utf8);

    wchar_t *wide = (wchar_t*)xiyuan_malloc(wide_len * sizeof(wchar_t));
    MultiByteToWideChar(CP_UTF8, 0, utf8, -1, wide, wide_len);

    int ansi_len = WideCharToMultiByte(CP_ACP, 0, wide, -1, NULL, 0, NULL, NULL);
    char *ansi = (char*)xiyuan_malloc(ansi_len + 1);
    WideCharToMultiByte(CP_ACP, 0, wide, -1, ansi, ansi_len, NULL, NULL);
    ansi[ansi_len] = '\0';

    xiyuan_free(wide);
    return ansi;
#else
    /* Unix/Linux/macOS 假设使用 UTF-8 编码，直接返回 */
    return xiyuan_strdup(utf8);
#endif
}

/**
 * @brief ANSI 转 UTF-8
 */
char* xiyuan_ansi_to_utf8(const char *ansi) {
    if (!ansi) return NULL;

#ifdef XIYUAN_PLATFORM_WINDOWS
    int wide_len = MultiByteToWideChar(CP_ACP, 0, ansi, -1, NULL, 0);
    if (wide_len == 0) return xiyuan_strdup(ansi);

    wchar_t *wide = (wchar_t*)xiyuan_malloc(wide_len * sizeof(wchar_t));
    MultiByteToWideChar(CP_ACP, 0, ansi, -1, wide, wide_len);

    int utf8_len = WideCharToMultiByte(CP_UTF8, 0, wide, -1, NULL, 0, NULL, NULL);
    char *utf8 = (char*)xiyuan_malloc(utf8_len + 1);
    WideCharToMultiByte(CP_UTF8, 0, wide, -1, utf8, utf8_len, NULL, NULL);
    utf8[utf8_len] = '\0';

    xiyuan_free(wide);
    return utf8;
#else
    return xiyuan_strdup(ansi);
#endif
}
