/**
 * @file xiyyuan_json.h
 * @brief XiYuan Mailbox JSON Extension Header
 */

#ifndef XIYUAN_JSON_H
#define XIYUAN_JSON_H

#include "xiyuan.h"

/* JSON 类型 */
typedef enum {
    XIYUAN_JSON_NULL    = 0,
    XIYUAN_JSON_BOOL    = 1,
    XIYUAN_JSON_NUMBER  = 2,
    XIYUAN_JSON_STRING  = 3,
    XIYUAN_JSON_ARRAY   = 4,
    XIYUAN_JSON_OBJECT  = 5,
} xiyuan_json_type_t;

/* JSON 值 */
typedef struct xiyuan_json_value_s xiyuan_json_value_t;

struct xiyuan_json_value_s {
    xiyuan_json_type_t type;

    union {
        bool b;                  /* 布尔值 */
        double n;                /* 数字 */
        char *s;                 /* 字符串 */
        struct {                 /* 数组 */
            xiyuan_json_value_t **data;
            size_t size;
        } a;
        struct {                 /* 对象 */
            char **keys;
            xiyuan_json_value_t **values;
            size_t size;
        } o;
    } v;
};

/* JSON 解析器配置 */
typedef struct {
    bool allow_comments;         /* 允许注释 */
    bool allow_trailing_comma;  /* 允许尾部逗号 */
    bool decode_numbers;        /* 解码数字 */
    bool use_bigint;            /* 使用大整数 */
} xiyuan_json_config_t;

/* API 声明 */

/* 解析与编码 */
XIYUAN_API xiyuan_json_value_t* xiyuan_json_parse(const char *json_str);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_parse_ex(const char *json_str, xiyuan_json_config_t *config);
XIYUAN_API char* xiyuan_json_encode(const xiyuan_json_value_t *value);
XIYUAN_API char* xiyuan_json_encode_pretty(const xiyuan_json_value_t *value);
XIYUAN_API void xiyuan_json_free_string(char *str);

/* 值操作 */
XIYUAN_API void xiyuan_json_free(xiyuan_json_value_t *value);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_null(void);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_bool(bool value);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_number(double value);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_string(const char *value);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_array(void);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_object(void);

/* 值访问 */
XIYUAN_API xiyuan_json_type_t xiyuan_json_get_type(const xiyuan_json_value_t *value);
XIYUAN_API bool xiyuan_json_is_null(const xiyuan_json_value_t *value);
XIYUAN_API bool xiyuan_json_is_bool(const xiyuan_json_value_t *value);
XIYUAN_API bool xiyuan_json_is_number(const xiyuan_json_value_t *value);
XIYUAN_API bool xiyuan_json_is_string(const xiyuan_json_value_t *value);
XIYUAN_API bool xiyuan_json_is_array(const xiyuan_json_value_t *value);
XIYUAN_API bool xiyuan_json_is_object(const xiyuan_json_value_t *value);

XIYUAN_API bool xiyuan_json_get_bool(const xiyuan_json_value_t *value, bool default_value);
XIYUAN_API double xiyuan_json_get_number(const xiyuan_json_value_t *value, double default_value);
XIYUAN_API const char* xiyuan_json_get_string(const xiyuan_json_value_t *value);
XIYUAN_API size_t xiyuan_json_get_array_size(const xiyuan_json_value_t *value);
XIYUAN_API size_t xiyuan_json_get_object_size(const xiyuan_json_value_t *value);

/* 数组操作 */
XIYUAN_API int xiyuan_json_array_push(xiyuan_json_value_t *array, xiyuan_json_value_t *value);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_array_get(const xiyuan_json_value_t *array, size_t index);
XIYUAN_API void xiyuan_json_array_set(xiyuan_json_value_t *array, size_t index, xiyuan_json_value_t *value);
XIYUAN_API void xiyuan_json_array_delete(xiyuan_json_value_t *array, size_t index);
XIYUAN_API void xiyuan_json_array_clear(xiyuan_json_value_t *array);

/* 对象操作 */
XIYUAN_API int xiyuan_json_object_set(xiyuan_json_value_t *object, const char *key, xiyuan_json_value_t *value);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_object_get(const xiyuan_json_value_t *object, const char *key);
XIYUAN_API void xiyuan_json_object_delete(xiyuan_json_value_t *object, const char *key);
XIYUAN_API void xiyuan_json_object_clear(xiyuan_json_value_t *object);
XIYUAN_API bool xiyuan_json_object_has(const xiyuan_json_value_t *object, const char *key);
XIYUAN_API const char* xiyuan_json_object_get_key(const xiyuan_json_value_t *object, size_t index);
XIYUAN_API xiyuan_json_value_t* xiyuan_json_object_get_value(const xiyuan_json_value_t *object, size_t index);

/* 错误处理 */
XIYUAN_API const char* xiyuan_json_get_error(void);
XIYUAN_API int xiyuan_json_get_error_line(void);

/* Lua 绑定 */
XIYUAN_API int luaopen_xiyuan_json(lua_State *L);

#endif /* XIYUAN_JSON_H */
