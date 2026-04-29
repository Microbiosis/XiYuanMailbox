/**
 * @file xiyuan_regex.c
 * @brief 汐源邮箱正则表达式扩展实现
 */

#include "xiyuan_regex.h"
#include <regex.h>
#include <stdlib.h>
#include <ctype.h>

/* ==================== 创建与销毁 ==================== */

/**
 * @brief 创建正则对象
 */
xiyuan_regex_t* xiyuan_regex_create(const char *pattern, int flags) {
    xiyuan_regex_t *regex = (xiyuan_regex_t*)xiyuan_malloc(sizeof(xiyuan_regex_t));
    if (!regex) return NULL;

    regex->preg = NULL;
    regex->flags = flags;
    regex->pattern = pattern ? xiyuan_strdup(pattern) : NULL;
    regex->compiled = false;

    if (pattern) {
        if (xiyuan_regex_compile(regex, pattern, flags) != 0) {
            xiyuan_regex_destroy(regex);
            return NULL;
        }
    }

    return regex;
}

/**
 * @brief 销毁正则对象
 */
void xiyuan_regex_destroy(xiyuan_regex_t *regex) {
    if (!regex) return;
    xiyuan_regex_free(regex);
    if (regex->pattern) xiyuan_free(regex->pattern);
    xiyuan_free(regex);
}

/* ==================== 编译 ==================== */

/**
 * @brief 编译正则表达式
 */
int xiyuan_regex_compile(xiyuan_regex_t *regex, const char *pattern, int flags) {
    int cflags = 0;
    int errcode;

    /* 清理旧的编译结果 */
    xiyuan_regex_free(regex);

    /* 设置标志 */
    if (flags & XIYUAN_REGEX_ICASE) cflags |= REG_ICASE;
    if (flags & XIYUAN_REGEX_NEWLINE) cflags |= REG_NEWLINE;
    if (flags & XIYUAN_REGEX_NOSUB) cflags |= REG_NOSUB;

    /* 分配正则结构 */
    regex->preg = (regex_t*)xiyuan_malloc(sizeof(regex_t));
    if (!regex->preg) return -1;

    /* 编译 */
    errcode = regcomp((regex_t*)regex->preg, pattern, cflags);
    if (errcode != 0) {
        xiyuan_free(regex->preg);
        regex->preg = NULL;
        return errcode;
    }

    if (regex->pattern) xiyuan_free(regex->pattern);
    regex->pattern = xiyuan_strdup(pattern);
    regex->flags = flags;
    regex->compiled = true;

    return 0;
}

/**
 * @brief 释放编译结果
 */
void xiyuan_regex_free(xiyuan_regex_t *regex) {
    if (!regex) return;
    if (regex->preg) {
        regfree((regex_t*)regex->preg);
        xiyuan_free(regex->preg);
        regex->preg = NULL;
    }
    regex->compiled = false;
}

/* ==================== 匹配 ==================== */

/**
 * @brief 完全匹配
 */
int xiyuan_regex_match(const xiyuan_regex_t *regex, const char *str) {
    if (!regex || !regex->compiled || !str) return -1;
    return regexec((regex_t*)regex->preg, str, 0, NULL, 0);
}

/**
 * @brief 搜索匹配
 */
int xiyuan_regex_search(const xiyuan_regex_t *regex, const char *str, int start, int end) {
    regmatch_t pmatch;
    int eflags = 0;
    size_t len;

    if (!regex || !regex->compiled || !str) return -1;

    len = xiyuan_strlen(str);
    if (start < 0) start = 0;
    if (end < 0 || (size_t)end > len) end = len;

    /* 设置搜索范围 */
    /* 注意: POSIX regex 不直接支持范围搜索，使用整个字符串后检查位置 */

    int ret = regexec((regex_t*)regex->preg, str, 1, &pmatch, eflags);
    if (ret != 0) return -1;

    /* 检查匹配位置是否在范围内 */
    if ((int)pmatch.rm_so >= start && (int)pmatch.rm_eo <= end) {
        return 0;
    }

    return -1;
}

/**
 * @brief 匹配所有结果
 */
int xiyuan_regex_match_all(const xiyuan_regex_t *regex, const char *str,
                            xiyuan_regex_match_t **matches, size_t *nmatch) {
    regmatch_t *pmatch = NULL;
    size_t alloc = 16;
    size_t count = 0;
    size_t offset = 0;
    size_t str_len;
    int ret;

    if (!regex || !regex->compiled || !str || !matches || !nmatch) return -1;

    *matches = NULL;
    *nmatch = 0;

    str_len = xiyuan_strlen(str);

    /* 分配初始空间 */
    pmatch = (regmatch_t*)xiyuan_malloc(alloc * sizeof(regmatch_t));
    if (!pmatch) return -1;

    while (offset <= str_len) {
        /* 扩展空间 */
        if (count >= alloc) {
            alloc *= 2;
            regmatch_t *new_pm = (regmatch_t*)xiyuan_realloc(pmatch, alloc * sizeof(regmatch_t));
            if (!new_pm) {
                /* 清理已有结果 */
                for (size_t i = 0; i < count; i++) {
                    xiyuan_free((*matches)[i].match);
                }
                xiyuan_free(*matches);
                xiyuan_free(pmatch);
                *matches = NULL;
                *nmatch = 0;
                return -1;
            }
            pmatch = new_pm;
        }

        ret = regexec((regex_t*)regex->preg, str + offset, 1, &pmatch[count], 0);
        if (ret != 0) break;

        /* 计算匹配的字符串 */
        char *match_str = (char*)xiyuan_malloc(pmatch[count].rm_eo - pmatch[count].rm_so + 1);
        if (match_str) {
            xiyuan_strncpy(match_str, str + offset + pmatch[count].rm_so,
                          pmatch[count].rm_eo - pmatch[count].rm_so);
            match_str[pmatch[count].rm_eo - pmatch[count].rm_so] = '\0';
        }

        /* 添加到结果 */
        if (count == 0) {
            *matches = (xiyuan_regex_match_t*)xiyuan_malloc(sizeof(xiyuan_regex_match_t));
        } else {
            xiyuan_regex_match_t *new_matches = (xiyuan_regex_match_t*)xiyuan_realloc(
                *matches, (count + 1) * sizeof(xiyuan_regex_match_t));
            if (new_matches) *matches = new_matches;
        }

        if (*matches) {
            (*matches)[count].rm_so = (int)(offset + pmatch[count].rm_so);
            (*matches)[count].rm_eo = (int)(offset + pmatch[count].rm_eo);
            (*matches)[count].match = match_str;
        }

        count++;

        /* 移动到下一个搜索位置 */
        if (pmatch[count - 1].rm_eo == pmatch[count - 1].rm_so) {
            offset++;  /* 防止无限循环 */
        } else {
            offset += pmatch[count - 1].rm_eo;
        }
    }

    xiyuan_free(pmatch);
    *nmatch = count;

    return count > 0 ? 0 : -1;
}

/* ==================== 替换 ==================== */

/**
 * @brief 替换匹配
 */
char* xiyuan_regex_replace(const xiyuan_regex_t *regex, const char *str,
                           const char *replacement, int nmatch) {
    xiyuan_regex_match_t *matches = NULL;
    size_t n = 0;
    size_t result_len = 0;
    char *result;
    size_t src_pos = 0;
    size_t i;

    if (!regex || !regex->compiled || !str) return NULL;
    if (!replacement) return xiyuan_strdup(str);

    /* 查找所有匹配 */
    xiyuan_regex_match_all(regex, str, &matches, &n);
    if (n == 0) return xiyuan_strdup(str);

    /* 计算结果长度 */
    result_len = xiyuan_strlen(str);
    for (i = 0; i < n; i++) {
        result_len -= (matches[i].rm_eo - matches[i].rm_so);
        result_len += xiyuan_strlen(replacement);
    }

    /* 分配结果 */
    result = (char*)xiyuan_malloc(result_len + 1);
    if (!result) {
        for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
        xiyuan_free(matches);
        return NULL;
    }

    /* 执行替换 */
    char *dst = result;
    src_pos = 0;

    for (i = 0; i < n; i++) {
        /* 复制匹配前的部分 */
        size_t copy_len = matches[i].rm_so - src_pos;
        xiyuan_strncpy(dst, str + src_pos, copy_len);
        dst += copy_len;

        /* 复制替换字符串 */
        xiyuan_strcpy(dst, replacement);
        dst += xiyuan_strlen(replacement);

        src_pos = matches[i].rm_eo;
    }

    /* 复制剩余部分 */
    xiyuan_strcpy(dst, str + src_pos);

    /* 清理 */
    for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
    xiyuan_free(matches);

    return result;
}

/**
 * @brief 回调替换
 */
char* xiyuan_regex_replace_callback(const xiyuan_regex_t *regex, const char *str,
                                     char* (*callback)(const char *match, void *data), void *data) {
    xiyuan_regex_match_t *matches = NULL;
    size_t n = 0;
    char *result;
    char *dst;
    size_t src_pos = 0;
    size_t result_len = 0;
    size_t i;
    char *replacement;

    if (!regex || !regex->compiled || !str || !callback) return NULL;

    /* 查找所有匹配 */
    xiyuan_regex_match_all(regex, str, &matches, &n);
    if (n == 0) return xiyuan_strdup(str);

    /* 计算结果长度（使用初始估计） */
    result_len = xiyuan_strlen(str) * 2;

    result = (char*)xiyuan_malloc(result_len);
    if (!result) {
        for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
        xiyuan_free(matches);
        return NULL;
    }

    /* 执行替换 */
    dst = result;
    src_pos = 0;

    for (i = 0; i < n; i++) {
        /* 调用回调获取替换字符串 */
        replacement = callback(matches[i].match, data);

        /* 确保空间足够 */
        size_t needed = (matches[i].rm_so - src_pos) + xiyuan_strlen(replacement ? replacement : "");
        while ((size_t)(dst - result) + needed >= result_len) {
            size_t offset = dst - result;
            result_len *= 2;
            char *new_result = (char*)xiyuan_realloc(result, result_len);
            if (!new_result) {
                xiyuan_free(result);
                for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
                xiyuan_free(matches);
                return NULL;
            }
            result = new_result;
            dst = result + offset;
        }

        /* 复制匹配前的部分 */
        size_t copy_len = matches[i].rm_so - src_pos;
        xiyuan_strncpy(dst, str + src_pos, copy_len);
        dst += copy_len;

        /* 复制替换字符串 */
        if (replacement) {
            xiyuan_strcpy(dst, replacement);
            dst += xiyuan_strlen(replacement);
            xiyuan_free(replacement);
        }

        src_pos = matches[i].rm_eo;
    }

    /* 复制剩余部分 */
    xiyuan_strcpy(dst, str + src_pos);

    /* 清理 */
    for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
    xiyuan_free(matches);

    return result;
}

/* ==================== 分割 ==================== */

/**
 * @brief 分割字符串
 */
char** xiyuan_regex_split(const xiyuan_regex_t *regex, const char *str, size_t *nparts) {
    xiyuan_regex_match_t *matches = NULL;
    size_t n = 0;
    char **parts;
    size_t src_pos = 0;
    size_t i;

    if (!regex || !regex->compiled || !str || !nparts) return NULL;

    *nparts = 0;

    /* 查找所有匹配 */
    xiyuan_regex_match_all(regex, str, &matches, &n);

    /* 分配结果数组 */
    parts = (char**)xiyuan_malloc((n + 1) * sizeof(char*));
    if (!parts) {
        for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
        xiyuan_free(matches);
        return NULL;
    }

    /* 分割 */
    for (i = 0; i < n; i++) {
        size_t len = matches[i].rm_so - src_pos;
        parts[i] = (char*)xiyuan_malloc(len + 1);
        if (parts[i]) {
            xiyuan_strncpy(parts[i], str + src_pos, len);
            parts[i][len] = '\0';
        }
        src_pos = matches[i].rm_eo;
    }

    /* 最后一部分 */
    parts[n] = xiyuan_strdup(str + src_pos);

    *nparts = n + 1;

    /* 清理 */
    for (i = 0; i < n; i++) xiyuan_free(matches[i].match);
    xiyuan_free(matches);

    return parts;
}

/* ==================== 工具函数 ==================== */

/**
 * @brief 获取捕获组数量
 */
int xiyuan_regex_get_capture_count(const xiyuan_regex_t *regex) {
    if (!regex || !regex->compiled) return 0;
    return ((regex_t*)regex->preg)->re_nsub + 1;
}

/**
 * @brief 获取错误信息
 */
const char* xiyuan_regex_get_error(int errcode) {
    static char buf[256];
    regerror(errcode, NULL, buf, sizeof(buf));
    return buf;
}

/**
 * @brief 转义特殊字符
 */
char* xiyuan_regex_escape(const char *str) {
    const char special[] = "\\^$.|?*+()[]{}";
    size_t len = xiyuan_strlen(str);
    char *result = (char*)xiyuan_malloc(len * 2 + 1);
    char *dst = result;
    const char *src = str;

    while (*src) {
        if (strchr(special, *src)) {
            *dst++ = '\\';
        }
        *dst++ = *src++;
    }
    *dst = '\0';

    return result;
}

/**
 * @brief 检查模式是否有效
 */
bool xiyuan_regex_is_valid(const char *pattern) {
    regex_t regex;
    int ret = regcomp(&regex, pattern, REG_EXTENDED);
    if (ret == 0) {
        regfree(&regex);
        return true;
    }
    return false;
}
