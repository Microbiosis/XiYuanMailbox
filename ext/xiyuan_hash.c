/*
xiyuan_hash.c - XiYuan Hash Module

汐源邮箱 - 潮汐之源，连接无限

提供常用哈希算法封装：MD5, SHA1, SHA256, SHA512 等。
*/

#include "xiyuan.h"

#include <openssl/md5.h>
#include <openssl/sha.h>
#include <openssl/hmac.h>
#include <openssl/evp.h>

#define HASH_MODULE_NAME "ext.bindings.hash"

/* Hash context */
typedef struct {
    const EVP_MD* type;
    EVP_MD_CTX* ctx;
    int initialized;
} xiyuan_hash_t;

/* Supported algorithms */
typedef struct {
    const char* name;
    const EVP_MD* (*func)(void);
    int size;
} hash_algorithm_t;

/* Forward declarations */
static int hash_digest(lua_State* L);
static int hash_hmac(lua_State* L);
static int hash_new(lua_State* L);
static int hash_update(lua_State* L);
static int hash_final(lua_State* L);
static int hash_reset(lua_State* L);
static int hash_gc(lua_State* L);

/* Module functions */
static const luaL_Reg hash_functions[] = {
    {"digest", hash_digest},
    {"hmac", hash_hmac},
    {"md5", hash_digest},
    {"sha1", hash_digest},
    {"sha256", hash_digest},
    {"sha512", hash_digest},
    {NULL, NULL}
};

/* Hash methods */
static const luaL_Reg hash_methods[] = {
    {"update", hash_update},
    {"final", hash_final},
    {"reset", hash_reset},
    {"__gc", hash_gc},
    {NULL, NULL}
};

/* Get hash context */
static xiyuan_hash_t* gethash(lua_State* L, int idx) {
    xiyuan_hash_t* h = (xiyuan_hash_t*)luaL_checkudata(L, idx, HASH_MODULE_NAME);
    if (!h) return NULL;
    return h;
}

/* OpenSSL init */
static void openssl_init(void) {
    static int inited = 0;
    if (!inited) {
        OpenSSL_add_all_algorithms();
        inited = 1;
    }
}

/* Get algorithm by name */
static const EVP_MD* get_algorithm(const char* name) {
    openssl_init();

    if (strcmp(name, "md5") == 0) return EVP_md5();
    if (strcmp(name, "sha1") == 0 || strcmp(name, "sha") == 0) return EVP_sha1();
    if (strcmp(name, "sha256") == 0) return EVP_sha256();
    if (strcmp(name, "sha384") == 0) return EVP_sha384();
    if (strcmp(name, "sha512") == 0) return EVP_sha512();

    return NULL;
}

/* Push hash result as hex string */
static void push_hex(lua_State* L, const unsigned char* data, size_t len) {
    char* hex = (char*)XIYUAN_ALLOC(len * 2 + 1);
    if (!hex) {
        luaL_error(L, "out of memory");
        return;
    }

    size_t i;
    for (i = 0; i < len; i++) {
        snprintf(hex + i * 2, 3, "%02x", data[i]);
    }
    hex[len * 2] = '\0';

    lua_pushlstring(L, hex, len * 2);
    XIYUAN_FREE(hex);
}

/* Digest (one-shot) */
static int hash_digest(lua_State* L) {
    const char* algo = luaL_checkstring(L, 1);
    size_t data_len;
    const char* data = luaL_checklstring(L, 2, &data_len);

    const EVP_MD* type = get_algorithm(algo);
    if (!type) {
        return luaL_error(L, "unsupported algorithm: %s", algo);
    }

    unsigned char digest[EVP_MAX_MD_SIZE];
    unsigned int digest_len;

    EVP_MD_CTX* ctx = EVP_MD_CTX_new();
    if (!ctx) {
        return luaL_error(L, "out of memory");
    }

    EVP_DigestInit_ex(ctx, type, NULL);
    EVP_DigestUpdate(ctx, data, data_len);
    EVP_DigestFinal_ex(ctx, digest, &digest_len);
    EVP_MD_CTX_free(ctx);

    push_hex(L, digest, digest_len);
    return 1;
}

/* HMAC */
static int hash_hmac(lua_State* L) {
    const char* algo = luaL_checkstring(L, 1);
    size_t data_len;
    const char* data = luaL_checklstring(L, 2, &data_len);
    size_t key_len;
    const char* key = luaL_checklstring(L, 3, &key_len);

    const EVP_MD* type = get_algorithm(algo);
    if (!type) {
        return luaL_error(L, "unsupported algorithm: %s", algo);
    }

    unsigned char digest[EVP_MAX_MD_SIZE];
    unsigned int digest_len;

    HMAC(type, key, key_len, (const unsigned char*)data, data_len,
         digest, &digest_len);

    push_hex(L, digest, digest_len);
    return 1;
}

/* Create new hash context */
static int hash_new(lua_State* L) {
    const char* algo = luaL_optstring(L, 1, "sha256");

    const EVP_MD* type = get_algorithm(algo);
    if (!type) {
        return luaL_error(L, "unsupported algorithm: %s", algo);
    }

    xiyuan_hash_t* h = (xiyuan_hash_t*)lua_newuserdata(L, sizeof(xiyuan_hash_t));
    memset(h, 0, sizeof(xiyuan_hash_t));

    h->type = type;
    h->ctx = EVP_MD_CTX_new();
    if (!h->ctx) {
        return luaL_error(L, "out of memory");
    }

    xiyuan_new_metatable(L, HASH_MODULE_NAME);
    lua_setmetatable(L, -2);

    EVP_DigestInit_ex(h->ctx, type, NULL);
    h->initialized = 1;

    return 1;
}

/* Update hash */
static int hash_update(lua_State* L) {
    xiyuan_hash_t* h = gethash(L, 1);
    if (!h) return 0;

    if (!h->initialized) {
        return luaL_error(L, "hash not initialized");
    }

    size_t data_len;
    const char* data = luaL_checklstring(L, 2, &data_len);

    EVP_DigestUpdate(h->ctx, data, data_len);

    lua_pushvalue(L, 1);
    return 1;
}

/* Finalize hash */
static int hash_final(lua_State* L) {
    xiyuan_hash_t* h = gethash(L, 1);
    if (!h) return 0;

    if (!h->initialized) {
        return luaL_error(L, "hash not initialized");
    }

    unsigned char digest[EVP_MAX_MD_SIZE];
    unsigned int digest_len;

    EVP_DigestFinal_ex(h->ctx, digest, &digest_len);

    /* Reset for reuse */
    EVP_DigestInit_ex(h->ctx, h->type, NULL);

    push_hex(L, digest, digest_len);
    return 1;
}

/* Reset hash */
static int hash_reset(lua_State* L) {
    xiyuan_hash_t* h = gethash(L, 1);
    if (!h) return 0;

    if (!h->initialized) {
        return luaL_error(L, "hash not initialized");
    }

    EVP_DigestInit_ex(h->ctx, h->type, NULL);

    lua_pushvalue(L, 1);
    return 1;
}

/* Garbage collector */
static int hash_gc(lua_State* L) {
    xiyuan_hash_t* h = (xiyuan_hash_t*)luaL_checkudata(L, 1, HASH_MODULE_NAME);
    if (h && h->ctx) {
        EVP_MD_CTX_free(h->ctx);
        h->ctx = NULL;
    }
    return 0;
}

/* Module entry point */
int luaopen_xiyuan_hash(lua_State* L) {
    openssl_init();

    luaL_newlibtable(L, hash_functions);
    luaL_setfuncs(L, hash_functions, 0);
    return 1;
}
