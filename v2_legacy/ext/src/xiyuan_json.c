/**
 * @file xiyyuan_json.c
 * @brief 汐源邮箱 JSON 扩展实现
 */

#include "xiyuan_json.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <math.h>

/* ==================== 错误处理 ==================== */

static const char *g_error_msg = "no error";
static int g_error_line = 0;

const char* xiyuan_json_get_error(void) {
    return g_error_msg;
}

int xiyuan_json_get_error_line(void) {
    return g_error_line;
}

static void xiyuan_json_set_error(const char *msg, int line) {
    g_error_msg = msg;
    g_error_line = line;
}

/* ==================== 内存管理 ==================== */

static void* xiyuan_json_realloc(void *ptr, size_t old_size, size_t new_size) {
    void *new_ptr = xiyuan_malloc(new_size);
    if (new_ptr && ptr) {
        memcpy(new_ptr, ptr, old_size < new_size ? old_size : new_size);
        xiyuan_free(ptr);
    }
    return new_ptr;
}

/* ==================== 值创建 ==================== */

xiyuan_json_value_t* xiyuan_json_null(void) {
    xiyuan_json_value_t *v = (xiyuan_json_value_t*)xiyuan_malloc(sizeof(xiyuan_json_value_t));
    if (v) {
        v->type = XIYUAN_JSON_NULL;
    }
    return v;
}

xiyuan_json_value_t* xiyuan_json_bool(bool value) {
    xiyuan_json_value_t *v = (xiyuan_json_value_t*)xiyuan_malloc(sizeof(xiyuan_json_value_t));
    if (v) {
        v->type = XIYUAN_JSON_BOOL;
        v->v.b = value;
    }
    return v;
}

xiyuan_json_value_t* xiyuan_json_number(double value) {
    xiyuan_json_value_t *v = (xiyuan_json_value_t*)xiyuan_malloc(sizeof(xiyuan_json_value_t));
    if (v) {
        v->type = XIYUAN_JSON_NUMBER;
        v->v.n = value;
    }
    return v;
}

xiyuan_json_value_t* xiyuan_json_string(const char *value) {
    xiyuan_json_value_t *v = (xiyuan_json_value_t*)xiyuan_malloc(sizeof(xiyuan_json_value_t));
    if (v) {
        v->type = XIYUAN_JSON_STRING;
        v->v.s = value ? xiyuan_strdup(value) : NULL;
    }
    return v;
}

xiyuan_json_value_t* xiyuan_json_array(void) {
    xiyuan_json_value_t *v = (xiyuan_json_value_t*)xiyuan_malloc(sizeof(xiyuan_json_value_t));
    if (v) {
        v->type = XIYUAN_JSON_ARRAY;
        v->v.a.data = NULL;
        v->v.a.size = 0;
    }
    return v;
}

xiyuan_json_value_t* xiyuan_json_object(void) {
    xiyuan_json_value_t *v = (xiyuan_json_value_t*)xiyuan_malloc(sizeof(xiyuan_json_value_t));
    if (v) {
        v->type = XIYUAN_JSON_OBJECT;
        v->v.o.keys = NULL;
        v->v.o.values = NULL;
        v->v.o.size = 0;
    }
    return v;
}

/* ==================== 值释放 ==================== */

void xiyuan_json_free(xiyuan_json_value_t *value) {
    size_t i;

    if (!value) return;

    switch (value->type) {
        case XIYUAN_JSON_STRING:
            if (value->v.s) xiyuan_free(value->v.s);
            break;

        case XIYUAN_JSON_ARRAY:
            for (i = 0; i < value->v.a.size; i++) {
                xiyuan_json_free(value->v.a.data[i]);
            }
            if (value->v.a.data) xiyuan_free(value->v.a.data);
            break;

        case XIYUAN_JSON_OBJECT:
            for (i = 0; i < value->v.o.size; i++) {
                if (value->v.o.keys[i]) xiyuan_free(value->v.o.keys[i]);
                xiyuan_json_free(value->v.o.values[i]);
            }
            if (value->v.o.keys) xiyuan_free(value->v.o.keys);
            if (value->v.o.values) xiyuan_free(value->v.o.values);
            break;

        default:
            break;
    }

    xiyuan_free(value);
}

void xiyuan_json_free_string(char *str) {
    if (str) xiyuan_free(str);
}

/* ==================== 值类型查询 ==================== */

xiyuan_json_type_t xiyuan_json_get_type(const xiyuan_json_value_t *value) {
    return value ? value->type : XIYUAN_JSON_NULL;
}

bool xiyuan_json_is_null(const xiyuan_json_value_t *value) {
    return value && value->type == XIYUAN_JSON_NULL;
}

bool xiyuan_json_is_bool(const xiyuan_json_value_t *value) {
    return value && value->type == XIYUAN_JSON_BOOL;
}

bool xiyuan_json_is_number(const xiyuan_json_value_t *value) {
    return value && value->type == XIYUAN_JSON_NUMBER;
}

bool xiyuan_json_is_string(const xiyuan_json_value_t *value) {
    return value && value->type == XIYUAN_JSON_STRING;
}

bool xiyuan_json_is_array(const xiyuan_json_value_t *value) {
    return value && value->type == XIYUAN_JSON_ARRAY;
}

bool xiyuan_json_is_object(const xiyuan_json_value_t *value) {
    return value && value->type == XIYUAN_JSON_OBJECT;
}

/* ==================== 值访问 ==================== */

bool xiyuan_json_get_bool(const xiyuan_json_value_t *value, bool default_value) {
    if (!value || value->type != XIYUAN_JSON_BOOL) return default_value;
    return value->v.b;
}

double xiyuan_json_get_number(const xiyuan_json_value_t *value, double default_value) {
    if (!value || value->type != XIYUAN_JSON_NUMBER) return default_value;
    return value->v.n;
}

const char* xiyuan_json_get_string(const xiyuan_json_value_t *value) {
    if (!value || value->type != XIYUAN_JSON_STRING) return NULL;
    return value->v.s;
}

size_t xiyuan_json_get_array_size(const xiyuan_json_value_t *value) {
    if (!value || value->type != XIYUAN_JSON_ARRAY) return 0;
    return value->v.a.size;
}

size_t xiyuan_json_get_object_size(const xiyuan_json_value_t *value) {
    if (!value || value->type != XIYUAN_JSON_OBJECT) return 0;
    return value->v.o.size;
}

/* ==================== 数组操作 ==================== */

int xiyuan_json_array_push(xiyuan_json_value_t *array, xiyuan_json_value_t *value) {
    if (!array || array->type != XIYUAN_JSON_ARRAY) return -1;

    array->v.a.data = (xiyuan_json_value_t**)xiyuan_json_realloc(
        array->v.a.data,
        array->v.a.size * sizeof(xiyuan_json_value_t*),
        (array->v.a.size + 1) * sizeof(xiyuan_json_value_t*)
    );

    if (!array->v.a.data) return -1;
    array->v.a.data[array->v.a.size++] = value;
    return 0;
}

xiyuan_json_value_t* xiyuan_json_array_get(const xiyuan_json_value_t *array, size_t index) {
    if (!array || array->type != XIYUAN_JSON_ARRAY) return NULL;
    if (index >= array->v.a.size) return NULL;
    return array->v.a.data[index];
}

void xiyuan_json_array_set(xiyuan_json_value_t *array, size_t index, xiyuan_json_value_t *value) {
    if (!array || array->type != XIYUAN_JSON_ARRAY) return;
    if (index >= array->v.a.size) return;
    xiyuan_json_free(array->v.a.data[index]);
    array->v.a.data[index] = value;
}

void xiyuan_json_array_delete(xiyuan_json_value_t *array, size_t index) {
    size_t i;
    if (!array || array->type != XIYUAN_JSON_ARRAY) return;
    if (index >= array->v.a.size) return;

    xiyuan_json_free(array->v.a.data[index]);

    for (i = index; i < array->v.a.size - 1; i++) {
        array->v.a.data[i] = array->v.a.data[i + 1];
    }
    array->v.a.size--;

    if (array->v.a.size == 0) {
        xiyuan_free(array->v.a.data);
        array->v.a.data = NULL;
    }
}

void xiyuan_json_array_clear(xiyuan_json_value_t *array) {
    size_t i;
    if (!array || array->type != XIYUAN_JSON_ARRAY) return;

    for (i = 0; i < array->v.a.size; i++) {
        xiyuan_json_free(array->v.a.data[i]);
    }
    if (array->v.a.data) xiyuan_free(array->v.a.data);
    array->v.a.data = NULL;
    array->v.a.size = 0;
}

/* ==================== 对象操作 ==================== */

int xiyuan_json_object_set(xiyuan_json_value_t *object, const char *key, xiyuan_json_value_t *value) {
    size_t i;
    if (!object || object->type != XIYUAN_JSON_OBJECT) return -1;

    /* 检查是否已存在 */
    for (i = 0; i < object->v.o.size; i++) {
        if (strcmp(object->v.o.keys[i], key) == 0) {
            xiyuan_json_free(object->v.o.values[i]);
            object->v.o.values[i] = value;
            return 0;
        }
    }

    /* 添加新键值对 */
    object->v.o.keys = (char**)xiyuan_json_realloc(
        object->v.o.keys,
        object->v.o.size * sizeof(char*),
        (object->v.o.size + 1) * sizeof(char*)
    );
    object->v.o.values = (xiyuan_json_value_t**)xiyuan_json_realloc(
        object->v.o.values,
        object->v.o.size * sizeof(xiyuan_json_value_t*),
        (object->v.o.size + 1) * sizeof(xiyuan_json_value_t*)
    );

    if (!object->v.o.keys || !object->v.o.values) return -1;

    object->v.o.keys[object->v.o.size] = xiyuan_strdup(key);
    object->v.o.values[object->v.o.size++] = value;
    return 0;
}

xiyuan_json_value_t* xiyuan_json_object_get(const xiyuan_json_value_t *object, const char *key) {
    size_t i;
    if (!object || object->type != XIYUAN_JSON_OBJECT) return NULL;

    for (i = 0; i < object->v.o.size; i++) {
        if (strcmp(object->v.o.keys[i], key) == 0) {
            return object->v.o.values[i];
        }
    }
    return NULL;
}

void xiyuan_json_object_delete(xiyuan_json_value_t *object, const char *key) {
    size_t i;
    if (!object || object->type != XIYUAN_JSON_OBJECT) return;

    for (i = 0; i < object->v.o.size; i++) {
        if (strcmp(object->v.o.keys[i], key) == 0) {
            xiyuan_free(object->v.o.keys[i]);
            xiyuan_json_free(object->v.o.values[i]);

            for (; i < object->v.o.size - 1; i++) {
                object->v.o.keys[i] = object->v.o.keys[i + 1];
                object->v.o.values[i] = object->v.o.values[i + 1];
            }
            object->v.o.size--;
            return;
        }
    }
}

void xiyuan_json_object_clear(xiyuan_json_value_t *object) {
    size_t i;
    if (!object || object->type != XIYUAN_JSON_OBJECT) return;

    for (i = 0; i < object->v.o.size; i++) {
        if (object->v.o.keys[i]) xiyuan_free(object->v.o.keys[i]);
        xiyuan_json_free(object->v.o.values[i]);
    }
    if (object->v.o.keys) xiyuan_free(object->v.o.keys);
    if (object->v.o.values) xiyuan_free(object->v.o.values);
    object->v.o.keys = NULL;
    object->v.o.values = NULL;
    object->v.o.size = 0;
}

bool xiyuan_json_object_has(const xiyuan_json_value_t *object, const char *key) {
    return xiyuan_json_object_get(object, key) != NULL;
}

const char* xiyuan_json_object_get_key(const xiyuan_json_value_t *object, size_t index) {
    if (!object || object->type != XIYUAN_JSON_OBJECT) return NULL;
    if (index >= object->v.o.size) return NULL;
    return object->v.o.keys[index];
}

xiyuan_json_value_t* xiyuan_json_object_get_value(const xiyuan_json_value_t *object, size_t index) {
    if (!object || object->type != XIYUAN_JSON_OBJECT) return NULL;
    if (index >= object->v.o.size) return NULL;
    return object->v.o.values[index];
}

/* ==================== JSON 编码 ==================== */

static void xiyuan_json_encode_value(const xiyuan_json_value_t *value, char **buf, size_t *buf_size, size_t *pos, bool pretty, int indent) {
    size_t i;
    char num_buf[64];

    if (!value) {
        /* null */
        const char *null_str = "null";
        while (*pos + xiyuan_strlen(null_str) >= *buf_size) {
            *buf = (char*)xiyuan_json_realloc(*buf, *buf_size, *buf_size * 2);
            *buf_size *= 2;
        }
        strcpy(*buf + *pos, null_str);
        *pos += 4;
        return;
    }

    switch (value->type) {
        case XIYUAN_JSON_NULL:
            strcpy(*buf + *pos, "null");
            *pos += 4;
            break;

        case XIYUAN_JSON_BOOL:
            if (value->v.b) {
                strcpy(*buf + *pos, "true");
                *pos += 4;
            } else {
                strcpy(*buf + *pos, "false");
                *pos += 5;
            }
            break;

        case XIYUAN_JSON_NUMBER:
            snprintf(num_buf, sizeof(num_buf), "%.14g", value->v.n);
            {
                size_t len = xiyuan_strlen(num_buf);
                while (*pos + len >= *buf_size) {
                    *buf = (char*)xiyuan_json_realloc(*buf, *buf_size, *buf_size * 2);
                    *buf_size *= 2;
                }
                strcpy(*buf + *pos, num_buf);
                *pos += len;
            }
            break;

        case XIYUAN_JSON_STRING: {
            char *encoded = (char*)xiyuan_malloc(xiyuan_strlen(value->v.s ? value->v.s : "") * 2 + 3);
            const char *src = value->v.s ? value->v.s : "";
            char *dst = encoded;
            *dst++ = '"';
            while (*src) {
                if (*src == '"' || *src == '\\') *dst++ = '\\';
                *dst++ = *src++;
            }
            *dst++ = '"';
            *dst = '\0';

            while (*pos + xiyuan_strlen(encoded) >= *buf_size) {
                *buf = (char*)xiyuan_json_realloc(*buf, *buf_size, *buf_size * 2);
                *buf_size *= 2;
            }
            strcpy(*buf + *pos, encoded);
            *pos += xiyuan_strlen(encoded);
            xiyuan_free(encoded);
            break;
        }

        case XIYUAN_JSON_ARRAY: {
            if (value->v.a.size == 0) {
                strcpy(*buf + *pos, "[]");
                *pos += 2;
            } else {
                strcpy(*buf + *pos, "[");
                *pos++;

                for (i = 0; i < value->v.a.size; i++) {
                    if (i > 0) {
                        strcpy(*buf + *pos, ",");
                        *pos++;
                    }
                    if (pretty) {
                        strcpy(*buf + *pos, "\n");
                        (*pos)++;
                    }
                    xiyuan_json_encode_value(value->v.a.data[i], buf, buf_size, pos, pretty, indent + 1);
                }

                if (pretty) {
                    strcpy(*buf + *pos, "\n]");
                    *pos += 2;
                } else {
                    strcpy(*buf + *pos, "]");
                    (*pos)++;
                }
            }
            break;
        }

        case XIYUAN_JSON_OBJECT: {
            if (value->v.o.size == 0) {
                strcpy(*buf + *pos, "{}");
                *pos += 2;
            } else {
                strcpy(*buf + *pos, "{");
                (*pos)++;

                for (i = 0; i < value->v.o.size; i++) {
                    if (i > 0) {
                        strcpy(*buf + *pos, ",");
                        *pos++;
                    }
                    if (pretty) {
                        strcpy(*buf + *pos, "\n");
                        (*pos)++;
                    }

                    /* Key */
                    {
                        char *encoded = (char*)xiyuan_malloc(xiyuan_strlen(value->v.o.keys[i]) * 2 + 3);
                        const char *src = value->v.o.keys[i];
                        char *dst = encoded;
                        *dst++ = '"';
                        while (*src) {
                            if (*src == '"' || *src == '\\') *dst++ = '\\';
                            *dst++ = *src++;
                        }
                        *dst++ = '"';
                        *dst = '\0';

                        while (*pos + xiyuan_strlen(encoded) >= *buf_size) {
                            *buf = (char*)xiyuan_json_realloc(*buf, *buf_size, *buf_size * 2);
                            *buf_size *= 2;
                        }
                        strcpy(*buf + *pos, encoded);
                        *pos += xiyuan_strlen(encoded);
                        xiyuan_free(encoded);
                    }

                    strcpy(*buf + *pos, ":");
                    (*pos)++;
                    if (pretty) {
                        strcpy(*buf + *pos, " ");
                        (*pos)++;
                    }

                    xiyuan_json_encode_value(value->v.o.values[i], buf, buf_size, pos, pretty, indent + 1);
                }

                if (pretty) {
                    strcpy(*buf + *pos, "\n}");
                    *pos += 2;
                } else {
                    strcpy(*buf + *pos, "}");
                    (*pos)++;
                }
            }
            break;
        }
    }
}

char* xiyuan_json_encode(const xiyuan_json_value_t *value) {
    size_t buf_size = 256;
    size_t pos = 0;
    char *buf = (char*)xiyuan_malloc(buf_size);

    xiyuan_json_encode_value(value, &buf, &buf_size, &pos, false, 0);
    return buf;
}

char* xiyuan_json_encode_pretty(const xiyuan_json_value_t *value) {
    size_t buf_size = 256;
    size_t pos = 0;
    char *buf = (char*)xiyuan_malloc(buf_size);

    xiyuan_json_encode_value(value, &buf, &buf_size, &pos, true, 0);
    return buf;
}
