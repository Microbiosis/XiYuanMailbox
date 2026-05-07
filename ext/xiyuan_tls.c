/*
xiyuan_tls.c - XiYuan TLS/SSL Module

汐源邮箱 - 潮汐之源，连接无限

提供 OpenSSL TLS 封装，支持 TLS 客户端/服务器。
*/

#include "xiyuan.h"

#include <openssl/ssl.h>
#include <openssl/err.h>
#include <openssl/rand.h>

#define TLS_MODULE_NAME "ext.bindings.tls"

#ifndef OPENSSL_VERSION_NUMBER
#error "OpenSSL is required"
#endif

/* TLS context wrapper */
typedef struct {
    SSL_CTX* ctx;
    SSL* ssl;
    intptr_t fd;       /* intptr_t to match SOCKET (Windows) / int (Unix) */
    int server;
    int verify_peer;
    int connected;
} xiyuan_tls_t;

/* Forward declarations */
static int tls_new_context(lua_State* L);
static int tls_connect(lua_State* L);
static int tls_accept(lua_State* L);
static int tls_handshake(lua_State* L);
static int tls_send(lua_State* L);
static int tls_recv(lua_State* L);
static int tls_close(lua_State* L);
static int tls_getpeercert(lua_State* L);
static int tls_gc(lua_State* L);
static int tls_tostring(lua_State* L);

/* Module functions */
static const luaL_Reg tls_functions[] = {
    {"new_context", tls_new_context},
    {NULL, NULL}
};

/* TLS methods */
static const luaL_Reg tls_methods[] = {
    {"connect", tls_connect},
    {"accept", tls_accept},
    {"handshake", tls_handshake},
    {"send", tls_send},
    {"recv", tls_recv},
    {"close", tls_close},
    {"getpeercert", tls_getpeercert},
    {"__gc", tls_gc},
    {"__tostring", tls_tostring},
    {NULL, NULL}
};

/* OpenSSL initialization */
static int openssl_inited = 0;

static void openssl_init(void) {
    if (!openssl_inited) {
        SSL_library_init();
        SSL_load_error_strings();
        OpenSSL_add_all_algorithms();
        RAND_poll();
        openssl_inited = 1;
    }
}

/* Push TLS object */
static int push_tls(lua_State* L, SSL_CTX* ctx, SSL* ssl, intptr_t fd, int server) {
    xiyuan_tls_t* t = (xiyuan_tls_t*)lua_newuserdata(L, sizeof(xiyuan_tls_t));
    t->ctx = ctx;
    t->ssl = ssl;
    t->fd = fd;
    t->server = server;
    t->verify_peer = 1;
    t->connected = 0;

    xiyuan_new_metatable(L, TLS_MODULE_NAME);
    lua_setmetatable(L, -2);

    return 1;
}

/* Get TLS from stack */
static xiyuan_tls_t* gettls(lua_State* L, int idx) {
    return (xiyuan_tls_t*)luaL_checkudata(L, idx, TLS_MODULE_NAME);
}

/* Get last SSL error */
static void push_ssl_error(lua_State* L) {
    unsigned long err = ERR_get_error();
    char err_buf[256];
    ERR_error_string_n(err, err_buf, sizeof(err_buf));
    lua_pushstring(L, err_buf);
}

/* Create new TLS context */
static int tls_new_context(lua_State* L) {
    openssl_init();

    int server = lua_toboolean(L, 1);

    SSL_CTX* ctx = SSL_CTX_new(server ? TLS_server_method() : TLS_client_method());
    if (!ctx) {
        push_ssl_error(L);
        return luaL_error(L, "failed to create SSL context: %s", lua_tostring(L, -1));
    }

    /* Set default options */
    SSL_CTX_set_options(ctx, SSL_OP_NO_SSLv2 | SSL_OP_NO_SSLv3);

    /* Set default verify mode */
    SSL_CTX_set_verify(ctx, SSL_VERIFY_NONE, NULL);

    lua_pushlightuserdata(L, ctx);
    return 1;
}

/* Connect (client) */
static int tls_connect(lua_State* L) {
    xiyuan_tls_t* t = gettls(L, 1);
    if (!t) return 0;

    intptr_t fd = (intptr_t)luaL_checkinteger(L, 2);
    const char* host = luaL_optstring(L, 3, NULL);

    t->fd = fd;
    t->server = 0;
    t->connected = 0;

    /* Create SSL connection */
    t->ssl = SSL_new(t->ctx);
    if (!t->ssl) {
        push_ssl_error(L);
        return luaL_error(L, "failed to create SSL: %s", lua_tostring(L, -1));
    }

    SSL_set_fd(t->ssl, (int)fd);

    if (host) {
        SSL_set_tlsext_host_name(t->ssl, host);
    }

    /* Perform handshake */
    int ret = SSL_connect(t->ssl);
    if (ret != 1) {
        int err = SSL_get_error(t->ssl, ret);
        push_ssl_error(L);
        return luaL_error(L, "SSL_connect failed (error %d): %s", err, lua_tostring(L, -1));
    }

    t->connected = 1;

    lua_pushboolean(L, 1);
    return 1;
}

/* Accept (server) */
static int tls_accept(lua_State* L) {
    xiyuan_tls_t* t = gettls(L, 1);
    if (!t) return 0;

    intptr_t fd = (intptr_t)luaL_checkinteger(L, 2);

    t->fd = fd;
    t->server = 1;
    t->connected = 0;

    t->ssl = SSL_new(t->ctx);
    if (!t->ssl) {
        push_ssl_error(L);
        return luaL_error(L, "failed to create SSL: %s", lua_tostring(L, -1));
    }

    SSL_set_fd(t->ssl, (int)fd);

    int ret = SSL_accept(t->ssl);
    if (ret != 1) {
        int err = SSL_get_error(t->ssl, ret);
        push_ssl_error(L);
        return luaL_error(L, "SSL_accept failed (error %d): %s", err, lua_tostring(L, -1));
    }

    t->connected = 1;

    lua_pushboolean(L, 1);
    return 1;
}

/* Handshake */
static int tls_handshake(lua_State* L) {
    xiyuan_tls_t* t = gettls(L, 1);
    if (!t) return 0;

    if (!t->ssl) {
        return luaL_error(L, "SSL not initialized");
    }

    int ret;
    if (t->server) {
        ret = SSL_accept(t->ssl);
    } else {
        ret = SSL_connect(t->ssl);
    }

    if (ret != 1) {
        int err = SSL_get_error(t->ssl, ret);
        if (err == SSL_ERROR_WANT_READ || err == SSL_ERROR_WANT_WRITE) {
            lua_pushstring(L, "want_io");
            return 1;
        }
        push_ssl_error(L);
        return luaL_error(L, "handshake failed (error %d): %s", err, lua_tostring(L, -1));
    }

    t->connected = 1;
    lua_pushboolean(L, 1);
    return 1;
}

/* Send */
static int tls_send(lua_State* L) {
    xiyuan_tls_t* t = gettls(L, 1);
    if (!t) return 0;

    if (!t->ssl) {
        return luaL_error(L, "SSL not initialized");
    }

    size_t len;
    const char* data = luaL_checklstring(L, 2, &len);

    int ret = SSL_write(t->ssl, data, len);
    if (ret <= 0) {
        int err = SSL_get_error(t->ssl, ret);
        if (err == SSL_ERROR_WANT_READ || err == SSL_ERROR_WANT_WRITE) {
            lua_pushinteger(L, 0);
            lua_pushstring(L, "want_io");
            return 2;
        }
        push_ssl_error(L);
        return luaL_error(L, "SSL_write failed: %s", lua_tostring(L, -1));
    }

    lua_pushinteger(L, ret);
    return 1;
}

/* Receive */
static int tls_recv(lua_State* L) {
    xiyuan_tls_t* t = gettls(L, 1);
    if (!t) return 0;

    if (!t->ssl) {
        return luaL_error(L, "SSL not initialized");
    }

    size_t len = luaL_optinteger(L, 2, 4096);

    char* buf = (char*)XIYUAN_ALLOC(len);
    if (!buf) {
        return luaL_error(L, "out of memory");
    }

    int ret = SSL_read(t->ssl, buf, len);
    if (ret <= 0) {
        XIYUAN_FREE(buf);

        int err = SSL_get_error(t->ssl, ret);
        if (err == SSL_ERROR_WANT_READ || err == SSL_ERROR_WANT_WRITE) {
            lua_pushnil(L);
            lua_pushstring(L, "want_io");
            return 2;
        }
        if (err == SSL_ERROR_ZERO_RETURN) {
            lua_pushnil(L);
            return 1;
        }
        push_ssl_error(L);
        return luaL_error(L, "SSL_read failed: %s", lua_tostring(L, -1));
    }

    lua_pushlstring(L, buf, ret);
    XIYUAN_FREE(buf);
    return 1;
}

/* Close */
static int tls_close(lua_State* L) {
    xiyuan_tls_t* t = (xiyuan_tls_t*)luaL_checkudata(L, 1, TLS_MODULE_NAME);
    if (!t) return 0;

    if (t->ssl) {
        SSL_shutdown(t->ssl);
        SSL_free(t->ssl);
        t->ssl = NULL;
    }

    lua_pushboolean(L, 1);
    return 1;
}

/* Get peer certificate */
static int tls_getpeercert(lua_State* L) {
    xiyuan_tls_t* t = gettls(L, 1);
    if (!t) return 0;

    if (!t->ssl) {
        return luaL_error(L, "SSL not initialized");
    }

    X509* cert = SSL_get_peer_certificate(t->ssl);
    if (!cert) {
        lua_pushnil(L);
        return 1;
    }

    /* Get subject */
    X509_NAME* name = X509_get_subject_name(cert);
    char* subject = X509_NAME_oneline(name, NULL, 0);

    lua_createtable(L, 0, 2);

    lua_pushstring(L, subject);
    lua_setfield(L, -2, "subject");

    /* Get issuer */
    name = X509_get_issuer_name(cert);
    char* issuer = X509_NAME_oneline(name, NULL, 0);
    lua_pushstring(L, issuer);
    lua_setfield(L, -2, "issuer");

    OPENSSL_free(subject);
    OPENSSL_free(issuer);
    X509_free(cert);

    return 1;
}

/* Garbage collector */
static int tls_gc(lua_State* L) {
    xiyuan_tls_t* t = (xiyuan_tls_t*)luaL_checkudata(L, 1, TLS_MODULE_NAME);
    if (t) {
        if (t->ssl) {
            SSL_shutdown(t->ssl);
            SSL_free(t->ssl);
            t->ssl = NULL;
        }
        if (t->ctx) {
            SSL_CTX_free(t->ctx);
            t->ctx = NULL;
        }
    }
    return 0;
}

/* tostring */
static int tls_tostring(lua_State* L) {
    xiyuan_tls_t* t = (xiyuan_tls_t*)luaL_checkudata(L, 1, TLS_MODULE_NAME);
    const char* type = t->server ? "server" : "client";
    lua_pushfstring(L, "tls: %s (%s)", type, t->connected ? "connected" : "disconnected");
    return 1;
}

/* Module entry point */
int luaopen_xiyuan_tls(lua_State* L) {
    openssl_init();

    luaL_newlibtable(L, tls_functions);
    luaL_setfuncs(L, tls_functions, 0);
    return 1;
}
