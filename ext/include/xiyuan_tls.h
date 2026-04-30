/**
 * @file xiyyuan_tls.h
 * @brief XiYuan Mailbox TLS Extension Header
 */

#ifndef XIYUAN_TLS_H
#define XIYUAN_TLS_H

/* XiYuan core - includes Lua headers */
#include "xiyuan.h"

/* TLS versions */
typedef enum {
    XIYUAN_TLS_SSL3   = 0x0300,
    XIYUAN_TLS_1_0   = 0x0301,
    XIYUAN_TLS_1_1   = 0x0302,
    XIYUAN_TLS_1_2   = 0x0303,
    XIYUAN_TLS_1_3   = 0x0304,
} xiyuan_tls_version_t;

/* TLS 协议 */
typedef enum {
    XIYUAN_TLS_PROTOCOL_CLIENT = 0,  /* 客户端模式 */
    XIYUAN_TLS_PROTOCOL_SERVER = 1,  /* 服务器模式 */
} xiyuan_tls_protocol_t;

/* 验证模式 */
typedef enum {
    XIYUAN_TLS_VERIFY_NONE          = 0,
    XIYUAN_TLS_VERIFY_PEER           = 1 << 0,
    XIYUAN_TLS_VERIFY_CLIENT_ONCE   = 1 << 1,
    XIYUAN_TLS_VERIFY_FAIL_IF_NO_PEER_CERT = 1 << 2,
} xiyuan_tls_verify_mode_t;

/* 汐源 TLS 上下文 */
typedef struct xiyuan_tls_ctx_s {
    void *ctx;                      /* 底层 TLS 上下文 */
    int min_version;                /* 最低 TLS 版本 */
    int max_version;                /* 最高 TLS 版本 */
    int verify_mode;                /* 验证模式 */
    char *ca_file;                  /* CA 证书文件 */
    char *ca_path;                  /* CA 证书目录 */
    char *cert_file;                /* 客户端证书 */
    char *key_file;                 /* 私钥文件 */
    char *password;                /* 私钥密码 */
    char *ciphers;                 /* 加密套件 */
    bool verify_depth;             /* 验证深度 */
    bool sni_enabled;              /* SNI 支持 */
    char *sni_name;                /* SNI 名称 */
} xiyuan_tls_ctx_t;

/* 汐源 TLS 连接 */
typedef struct xiyuan_tls_s {
    xiyuan_tls_ctx_t *ctx;          /* TLS 上下文 */
    void *ssl;                      /* SSL 连接 */
    int fd;                         /* 底层 socket */
    char *server_name;              /* 服务器名称 */
    bool connected;                 /* 是否已连接 */
    char *cipher;                   /* 当前加密套件 */
    int protocol_version;           /* 协议版本 */
} xiyuan_tls_t;

/* 证书信息 */
typedef struct {
    char *subject;                  /* 主题 */
    char *issuer;                   /* 颁发者 */
    char *serial;                   /* 序列号 */
    char *not_before;               /* 生效时间 */
    char *not_after;                /* 过期时间 */
    char *fingerprint;              /* 指纹 */
    int key_type;                   /* 密钥类型 */
    int key_bits;                   /* 密钥长度 */
} xiyuan_tls_cert_info_t;

/* API 声明 */

/* 上下文操作 */
XIYUAN_API xiyuan_tls_ctx_t* xiyuan_tls_ctx_new(int min_version, int max_version);
XIYUAN_API void xiyuan_tls_ctx_free(xiyuan_tls_ctx_t *ctx);

XIYUAN_API int xiyuan_tls_ctx_set_verify(xiyuan_tls_ctx_t *ctx, int mode);
XIYUAN_API int xiyuan_tls_ctx_set_ca(xiyuan_tls_ctx_t *ctx, const char *ca_file, const char *ca_path);
XIYUAN_API int xiyuan_tls_ctx_set_cert(xiyuan_tls_ctx_t *ctx, const char *cert_file, const char *key_file, const char *password);
XIYUAN_API int xiyuan_tls_ctx_set_ciphers(xiyuan_tls_ctx_t *ctx, const char *ciphers);
XIYUAN_API int xiyuan_tls_ctx_set_sni(xiyuan_tls_ctx_t *ctx, const char *name);

/* 连接操作 */
XIYUAN_API xiyuan_tls_t* xiyuan_tls_new(xiyuan_tls_ctx_t *ctx);
XIYUAN_API void xiyuan_tls_free(xiyuan_tls_t *tls);
XIYUAN_API int xiyuan_tls_set_fd(xiyuan_tls_t *tls, int fd);
XIYUAN_API int xiyuan_tls_connect(xiyuan_tls_t *tls, const char *host, int port);
XIYUAN_API int xiyuan_tls_accept(xiyuan_tls_t *tls);
XIYUAN_API int xiyuan_tls_shutdown(xiyuan_tls_t *tls);
XIYUAN_API int xiyuan_tls_close(xiyuan_tls_t *tls);

/* 数据传输 */
XIYUAN_API int xiyuan_tls_read(xiyuan_tls_t *tls, char *buf, size_t len);
XIYUAN_API int xiyuan_tls_write(xiyuan_tls_t *tls, const char *buf, size_t len);
XIYUAN_API int xiyuan_tls_pending(xiyuan_tls_t *tls);

/* 证书操作 */
XIYUAN_API xiyuan_tls_cert_info_t* xiyuan_tls_get_peer_cert(xiyuan_tls_t *tls);
XIYUAN_API void xiyuan_tls_free_cert_info(xiyuan_tls_cert_info_t *info);
XIYUAN_API bool xiyuan_tls_verify_cert(xiyuan_tls_t *tls);

/* 握手状态 */
XIYUAN_API bool xiyuan_tls_is_established(xiyuan_tls_t *tls);
XIYUAN_API const char* xiyuan_tls_get_cipher(xiyuan_tls_t *tls);
XIYUAN_API int xiyuan_tls_get_protocol_version(xiyuan_tls_t *tls);
XIYUAN_API const char* xiyuan_tls_get_version_string(int version);

/* 错误处理 */
XIYUAN_API const char* xiyuan_tls_get_error_string(int err);
XIYUAN_API int xiyuan_tls_get_error(xiyuan_tls_t *tls);

/* 工具 */
XIYUAN_API char* xiyuan_tls_compute_fingerprint(const char *data, size_t len, const char *algo);
XIYUAN_API int xiyuan_tls_random_bytes(char *buf, size_t len);

/* Lua 绑定 */
XIYUAN_API int luaopen_xiyuan_tls(lua_State *L);

#endif /* XIYUAN_TLS_H */
