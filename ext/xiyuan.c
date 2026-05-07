/*
xiyuan.c - XiYuan Mailbox C Extension Implementation

汐源邮箱 - 潮汐之源，连接无限

公共函数实现。
*/

#include "xiyuan.h"
#include <stdarg.h>
#include <ctype.h>

/* String utilities */

char* xiyuan_strdup(const char* str) {
    if (!str) return NULL;
    size_t len = strlen(str) + 1;
    char* dup = (char*)XIYUAN_ALLOC(len);
    if (dup) {
        memcpy(dup, str, len);
    }
    return dup;
}

char* xiyuan_strndup(const char* str, size_t n) {
    if (!str) return NULL;
    size_t len = strlen(str);
    if (len > n) len = n;
    char* dup = (char*)XIYUAN_ALLOC(len + 1);
    if (dup) {
        memcpy(dup, str, len);
        dup[len] = '\0';
    }
    return dup;
}

char* xiyuan_strjoin(const char* sep, ...) {
    va_list args;
    va_start(args, sep);

    xiyuan_buffer_t* buf = xiyuan_buffer_new(256);
    if (!buf) {
        va_end(args);
        return NULL;
    }

    const char* s;
    int first = 1;

    while ((s = va_arg(args, const char*)) != NULL) {
        if (!first && sep) {
            xiyuan_buffer_append(buf, sep, strlen(sep));
        }
        xiyuan_buffer_append(buf, s, strlen(s));
        first = 0;
    }

    va_end(args);

    char* result = xiyuan_buffer_release(buf);
    return result;
}

int xiyuan_strendswith(const char* str, const char* suffix) {
    if (!str || !suffix) return 0;
    size_t slen = strlen(str);
    size_t flen = strlen(suffix);
    if (flen > slen) return 0;
    return strcmp(str + slen - flen, suffix) == 0;
}

int xiyuan_strstartswith(const char* str, const char* prefix) {
    if (!str || !prefix) return 0;
    size_t slen = strlen(str);
    size_t flen = strlen(prefix);
    if (flen > slen) return 0;
    return strncmp(str, prefix, flen) == 0;
}

char* xiyuan_strtrim(char* str) {
    if (!str) return NULL;
    return xiyuan_strrtrim(xiyuan_strltrim(str));
}

char* xiyuan_strrtrim(char* str) {
    if (!str) return NULL;
    size_t len = strlen(str);
    while (len > 0 && isspace((unsigned char)str[len - 1])) {
        str[--len] = '\0';
    }
    return str;
}

char* xiyuan_strltrim(char* str) {
    if (!str) return NULL;
    char* p = str;
    while (*p && isspace((unsigned char)*p)) {
        p++;
    }
    if (p != str) {
        size_t len = strlen(p) + 1;
        memmove(str, p, len);
    }
    return str;
}

/* Error handling */

const char* xiyuan_error_string(int err) {
    switch (err) {
        case XIYUAN_OK:     return "success";
        case XIYUAN_ERROR:  return "error";
        case XIYUAN_ENOMEM: return "out of memory";
        case XIYUAN_EINVAL: return "invalid argument";
        case XIYUAN_EIO:    return "I/O error";
        default:            return "unknown error";
    }
}

/* Buffer */

xiyuan_buffer_t* xiyuan_buffer_new(size_t initial_capacity) {
    xiyuan_buffer_t* buf = (xiyuan_buffer_t*)XIYUAN_ALLOC(sizeof(xiyuan_buffer_t));
    if (!buf) return NULL;

    if (initial_capacity == 0) initial_capacity = 256;

    buf->data = (char*)XIYUAN_ALLOC(initial_capacity);
    if (!buf->data) {
        XIYUAN_FREE(buf);
        return NULL;
    }

    buf->data[0] = '\0';
    buf->size = 0;
    buf->capacity = initial_capacity;

    return buf;
}

void xiyuan_buffer_free(xiyuan_buffer_t* buf) {
    if (buf) {
        XIYUAN_FREE(buf->data);
        XIYUAN_FREE(buf);
    }
}

int xiyuan_buffer_append(xiyuan_buffer_t* buf, const char* data, size_t len) {
    if (!buf || !data) return XIYUAN_EINVAL;

    size_t needed = buf->size + len + 1;
    if (needed > buf->capacity) {
        size_t new_cap = buf->capacity * 2;
        /* 防止 SIZE_MAX 溢出：当扩容已足够或即将溢出时直接使用 needed */
        if (new_cap < buf->capacity || new_cap >= SIZE_MAX / 2) {
            new_cap = needed;
        } else {
            while (new_cap < needed) new_cap *= 2;
        }

        char* new_data = (char*)XIYUAN_REALLOC(buf->data, new_cap);
        if (!new_data) return XIYUAN_ENOMEM;

        buf->data = new_data;
        buf->capacity = new_cap;
    }

    memcpy(buf->data + buf->size, data, len);
    buf->size += len;
    buf->data[buf->size] = '\0';

    return XIYUAN_OK;
}

int xiyuan_buffer_append_char(xiyuan_buffer_t* buf, char c) {
    if (!buf) return XIYUAN_EINVAL;

    if (buf->size + 2 > buf->capacity) {
        size_t new_cap = buf->capacity * 2;
        if (new_cap < buf->capacity || new_cap >= SIZE_MAX / 2) {
            new_cap = buf->size + 2;
        }
        char* new_data = (char*)XIYUAN_REALLOC(buf->data, new_cap);
        if (!new_data) return XIYUAN_ENOMEM;
        buf->data = new_data;
        buf->capacity = new_cap;
    }

    buf->data[buf->size++] = c;
    buf->data[buf->size] = '\0';
    return XIYUAN_OK;
}

int xiyuan_buffer_clear(xiyuan_buffer_t* buf) {
    if (!buf) return XIYUAN_EINVAL;
    buf->data[0] = '\0';
    buf->size = 0;
    return XIYUAN_OK;
}

char* xiyuan_buffer_release(xiyuan_buffer_t* buf) {
    if (!buf) return NULL;
    char* data = buf->data;
    XIYUAN_FREE(buf);
    return data;
}

/* Lua utilities */

void xiyuan_push_value(lua_State* L, int idx) {
    lua_pushvalue(L, idx);
}

int xiyuan_get_field(lua_State* L, int idx, const char* field) {
    idx = lua_absindex(L, idx);
    lua_getfield(L, idx, field);
    return lua_isnil(L, -1) ? 0 : 1;
}

int xiyuan_set_field(lua_State* L, int idx, const char* field) {
    idx = lua_absindex(L, idx);
    lua_setfield(L, idx, field);
    return XIYUAN_OK;
}

int xiyuan_new_metatable(lua_State* L, const char* name) {
    if (luaL_newmetatable(L, name)) {
        lua_pushvalue(L, -1);
        lua_setfield(L, -2, "__index");
        return 1;
    }
    return 0;
}

void xiyuan_set_methods(lua_State* L, const luaL_Reg* methods) {
    luaL_setfuncs(L, methods, 0);
}

int xiyuan_new_userdata(lua_State* L, size_t size, const char* name) {
    void* ud = lua_newuserdata(L, size);
    memset(ud, 0, size);

    if (name) {
        xiyuan_new_metatable(L, name);
        lua_setmetatable(L, -2);
    }

    return 1;
}
