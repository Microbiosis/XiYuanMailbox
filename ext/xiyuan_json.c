/*
xiyuan_json.c - XiYuan JSON Module

汐源邮箱 - 潮汐之源，连接无限

提供高性能 JSON 解析和序列化功能。
*/

#include "xiyuan.h"
#include <jansson.h>

#define JSON_MODULE_NAME "ext.bindings.json"

/* Buffer for building JSON strings */
typedef struct {
    lua_State* L;
    xiyuan_buffer_t* buf;
    int indent;
    int pretty;
} json_writer_t;

/* Forward declarations */
static int json_parse(lua_State* L);
static int json_stringify(lua_State* L);
static int json_validate(lua_State* L);
static int json_module(lua_State* L);

/* Module functions */
static const luaL_Reg json_functions[] = {
    {"parse", json_parse},
    {"stringify", json_stringify},
    {"encode", json_stringify},
    {"validate", json_validate},
    {NULL, NULL}
};

/* Push JSON value to Lua stack */
static int push_json_value(lua_State* L, json_t* json) {
    switch (json_typeof(json)) {
        case JSON_NULL:
            lua_pushnil(L);
            break;

        case JSON_TRUE:
            lua_pushboolean(L, 1);
            break;

        case JSON_FALSE:
            lua_pushboolean(L, 0);
            break;

        case JSON_INTEGER:
            lua_pushinteger(L, json_integer_value(json));
            break;

        case JSON_REAL:
            lua_pushnumber(L, json_real_value(json));
            break;

        case JSON_STRING:
            lua_pushstring(L, json_string_value(json));
            break;

        case JSON_ARRAY: {
            int i;
            int size = json_array_size(json);
            lua_createtable(L, size, 0);
            for (i = 0; i < size; i++) {
                json_t* val = json_array_get(json, i);
                push_json_value(L, val);
                lua_rawseti(L, -2, i + 1);
            }
            break;
        }

        case JSON_OBJECT: {
            const char* key;
            json_t* val;
            lua_createtable(L, 0, json_object_size(json));
            json_object_foreach(json, key, val) {
                push_json_value(L, val);
                lua_setfield(L, -2, key);
            }
            break;
        }

        default:
            return luaL_error(L, "unknown JSON type");
    }

    return 1;
}

/* Parse JSON string */
static int json_parse(lua_State* L) {
    const char* str = luaL_checkstring(L, 1);
    json_error_t error;

    json_t* json = json_loads(str, 0, &error);
    if (!json) {
        return luaL_error(L, "parse error at line %d: %s", error.line, error.text);
    }

    int n = push_json_value(L, json);
    json_decref(json);

    return n;
}

/* Stringify Lua value to JSON */
static void write_json_value(json_writer_t* w, int idx);
static void write_json_string(json_writer_t* w, const char* str) {
    xiyuan_buffer_append_char(w->buf, '"');
    while (*str) {
        char c = *str++;
        switch (c) {
            case '"':  xiyuan_buffer_append(w->buf, "\\\"", 2); break;
            case '\\': xiyuan_buffer_append(w->buf, "\\\\", 2); break;
            case '\b': xiyuan_buffer_append(w->buf, "\\b", 2); break;
            case '\f': xiyuan_buffer_append(w->buf, "\\f", 2); break;
            case '\n': xiyuan_buffer_append(w->buf, "\\n", 2); break;
            case '\r': xiyuan_buffer_append(w->buf, "\\r", 2); break;
            case '\t': xiyuan_buffer_append(w->buf, "\\t", 2); break;
            default:
                if ((unsigned char)c < 32) {
                    char buf[8];
                    snprintf(buf, sizeof(buf), "\\u%04x", (unsigned char)c);
                    xiyuan_buffer_append(w->buf, buf, 6);
                } else {
                    xiyuan_buffer_append_char(w->buf, c);
                }
        }
    }
    xiyuan_buffer_append_char(w->buf, '"');
}

static void write_json_indent(json_writer_t* w) {
    if (w->pretty) {
        int i;
        for (i = 0; i < w->indent; i++) {
            xiyuan_buffer_append_char(w->buf, ' ');
        }
    }
}

static void write_json_value(json_writer_t* w, int idx) {
    lua_State* L = w->L;

    switch (lua_type(L, idx)) {
        case LUA_TNIL:
            xiyuan_buffer_append(w->buf, "null", 4);
            break;

        case LUA_TBOOLEAN:
            xiyuan_buffer_append(w->buf, lua_toboolean(L, idx) ? "true" : "false", 5);
            break;

        case LUA_TNUMBER:
            if (lua_isinteger(L, idx)) {
                char buf[32];
                snprintf(buf, sizeof(buf), "%" PRId64, (int64_t)lua_tointeger(L, idx));
                xiyuan_buffer_append(w->buf, buf, strlen(buf));
            } else {
                char buf[64];
                snprintf(buf, sizeof(buf), "%.17g", lua_tonumber(L, idx));
                xiyuan_buffer_append(w->buf, buf, strlen(buf));
            }
            break;

        case LUA_TSTRING:
            write_json_string(w, lua_tostring(L, idx));
            break;

        case LUA_TTABLE: {
            /* Check if array or object */
            int is_array = 1;
            int size = 0;
            lua_pushnil(L);
            while (lua_next(L, idx) != 0) {
                if (lua_type(L, -2) != LUA_TNUMBER) {
                    is_array = 0;
                    lua_pop(L, 2);
                    break;
                }
                int n = (int)lua_tointeger(L, -2);
                if (n < 1 || n > lua_rawlen(L, idx)) {
                    is_array = 0;
                    lua_pop(L, 2);
                    break;
                }
                size++;
                lua_pop(L, 1);
            }

            if (is_array && size > 0) {
                xiyuan_buffer_append_char(w->buf, '[');
                int i;
                for (i = 1; i <= size; i++) {
                    if (i > 1) {
                        xiyuan_buffer_append_char(w->buf, ',');
                    }
                    lua_rawgeti(L, idx, i);
                    write_json_value(w, -1);
                    lua_pop(L, 1);
                }
                xiyuan_buffer_append_char(w->buf, ']');
            } else {
                xiyuan_buffer_append_char(w->buf, '{');
                int first = 1;
                lua_pushnil(L);
                while (lua_next(L, idx) != 0) {
                    if (!first) {
                        xiyuan_buffer_append_char(w->buf, ',');
                    }
                    first = 0;
                    if (lua_type(L, -2) == LUA_TSTRING) {
                        write_json_string(w, lua_tostring(L, -2));
                    } else {
                        write_json_string(w, tostring(luaL_checkinteger(L, -2)));
                    }
                    xiyuan_buffer_append_char(w->buf, ':');
                    if (w->pretty) {
                        xiyuan_buffer_append_char(w->buf, ' ');
                    }
                    write_json_value(w, -1);
                    lua_pop(L, 1);
                }
                xiyuan_buffer_append_char(w->buf, '}');
            }
            break;
        }

        default:
            xiyuan_buffer_append(w->buf, "null", 4);
            break;
    }
}

static int json_stringify(lua_State* L) {
    int idx = 1;

    /* Check for options */
    int pretty = 0;
    if (lua_istable(L, idx)) {
        lua_getfield(L, idx, "pretty");
        pretty = lua_toboolean(L, -1);
        lua_pop(L, 1);

        /* Look for value at next index */
        idx++;
    }

    json_writer_t w;
    w.L = L;
    w.buf = xiyuan_buffer_new(256);
    w.indent = 0;
    w.pretty = pretty;

    if (!w.buf) {
        return luaL_error(L, "out of memory");
    }

    write_json_value(&w, idx);
    xiyuan_buffer_append_char(w.buf, '\0');

    lua_pop(L, idx - 1);
    lua_pushstring(L, w.buf->data);

    xiyuan_buffer_free(w.buf);
    return 1;
}

static int json_validate(lua_State* L) {
    const char* str = luaL_checkstring(L, 1);
    json_error_t error;

    json_t* json = json_loads(str, 0, &error);
    if (!json) {
        lua_pushboolean(L, 0);
        lua_pushstring(L, error.text);
        return 2;
    }

    lua_pushboolean(L, 1);
    json_decref(json);
    return 1;
}

static int json_module(lua_State* L) {
    luaL_newlibtable(L, json_functions);
    luaL_setfuncs(L, json_functions, 0);
    return 1;
}

/* Module entry point */
int luaopen_xiyuan_json(lua_State* L) {
    return json_module(L);
}
