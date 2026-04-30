/**
 * @file xiyyuan_regex.h
 * @brief XiYuan Mailbox Regex Extension Header
 */

#ifndef XIYUAN_REGEX_H
#define XIYUAN_REGEX_H

#include "xiyuan.h"

/* 正则标志 */
typedef enum {
    XIYUAN_REGEX_NONE        = 0,
    XIYUAN_REGEX_ICASE       = 1 << 0,  /* 不区分大小写 */
    XIYUAN_REGEX_NEWLINE     = 1 << 1,  /* 换行符特殊处理 */
    XIYUAN_REGEX_NOSUB       = 1 << 2,  /* 不记录子匹配 */
    XIYUAN_REGEX_OPTIMIZE    = 1 << 3,  /* 优化匹配速度 */
} xiyuan_regex_flag_t;

/* 汐源正则匹配结果 */
typedef struct {
    int rm_so;       /* 匹配起始位置 */
    int rm_eo;       /* 匹配结束位置 */
    char *match;     /* 匹配的字符串（需释放） */
} xiyuan_regex_match_t;

/* 汐源正则对象 */
typedef struct xiyuan_regex_s {
    void *preg;                      /* 平台相关正则句柄 */
    int flags;                       /* 标志 */
    char *pattern;                   /* 原始模式 */
    bool compiled;                   /* 是否已编译 */
} xiyuan_regex_t;

/* API 声明 */

/* 创建与销毁 */
XIYUAN_API xiyuan_regex_t* xiyuan_regex_create(const char *pattern, int flags);
XIYUAN_API void xiyuan_regex_destroy(xiyuan_regex_t *regex);

/* 编译 */
XIYUAN_API int xiyuan_regex_compile(xiyuan_regex_t *regex, const char *pattern, int flags);
XIYUAN_API void xiyuan_regex_free(xiyuan_regex_t *regex);

/* 匹配 */
XIYUAN_API int xiyuan_regex_match(const xiyuan_regex_t *regex, const char *str);
XIYUAN_API int xiyuan_regex_search(const xiyuan_regex_t *regex, const char *str, int start, int end);
XIYUAN_API int xiyuan_regex_match_all(const xiyuan_regex_t *regex, const char *str,
                                       xiyuan_regex_match_t **matches, size_t *nmatch);

/* 替换 */
XIYUAN_API char* xiyuan_regex_replace(const xiyuan_regex_t *regex, const char *str,
                                       const char *replacement, int nmatch);
XIYUAN_API char* xiyuan_regex_replace_callback(const xiyuan_regex_t *regex, const char *str,
                                                char* (*callback)(const char *match, void *data), void *data);

/* 分割 */
XIYUAN_API char** xiyuan_regex_split(const xiyuan_regex_t *regex, const char *str, size_t *nparts);

/* 工具 */
XIYUAN_API int xiyuan_regex_get_capture_count(const xiyuan_regex_t *regex);
XIYUAN_API const char* xiyuan_regex_get_error(int errcode);
XIYUAN_API char* xiyuan_regex_escape(const char *str);
XIYUAN_API bool xiyuan_regex_is_valid(const char *pattern);

/* Lua 绑定 */
XIYUAN_API int luaopen_xiyuan_regex(lua_State *L);

#endif /* XIYUAN_REGEX_H */
