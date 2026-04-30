/**
 * @file xiyuan_tls.c
 * @brief XiYuan Mailbox TLS Extension Implementation
 */

#include "xiyuan_tls.h"
#include <openssl/ssl.h>
#include <openssl/err.h>
#include <openssl/rand.h>
#include <openssl/x509.h>
#include <openssl/x509_vfy.h>
#include <unistd.h>
#include <fcntl.h>

/* ==================== 全局初始化 ==================== */

static bool g_openssl_initialized = false;

static void xiyuan_tls_init(void) {
    if (!g_openssl_initialized) {
        SSL_library_init();
        SSL_load_error_strings();
        OpenSSL_add_all_algorithms();
        g_openssl_initialized = true;
        XIYUAN_INFO("OpenSSL initialized: %s", OpenSSL_version(OPENSSL_VERSION));
    }
}

/* ==================== 上下文操作 ==================== */

xiyuan_tls_ctx_t* xiyuan_tls_ctx_new(int min_version, int max_version) {
    xiyuan_tls_init();

    xiyuan_tls_ctx_t *ctx = (xiyuan_tls_ctx_t*)xiyuan_malloc(sizeof(xiyuan_tls_ctx_t));
    if (!ctx) return NULL;

    memset(ctx, 0, sizeof(xiyuan_tls_ctx_t));

    /* 创建 OpenSSL 上下文 */
    ctx->ctx = SSL_CTX_new(TLS_client_method());
    if (!ctx->ctx) {
        XIYUAN_ERROR("Failed to create TLS context");
        xiyuan_free(ctx);
        return NULL;
    }

    /* 设置版本范围 */
    ctx->min_version = min_version > 0 ? min_version : XIYUAN_TLS_1_2;
    ctx->max_version = max_version > 0 ? max_version : XIYUAN_TLS_1_3;

    /* 默认设置 */
    SSL_CTX_set_min_proto_version(ctx->ctx, ctx->min_version);
    SSL_CTX_set_max_proto_version(ctx->ctx, ctx->max_version);

    /* 默认不验证证书（用于 IMAP/SMTP 预连接） */
    ctx->verify_mode = XIYUAN_TLS_VERIFY_NONE;

    XIYUAN_DEBUG("TLS context created: min=%d, max=%d", ctx->min_version, ctx->max_version);
    return ctx;
}

void xiyuan_tls_ctx_free(xiyuan_tls_ctx_t *ctx) {
    if (!ctx) return;
    if (ctx->ctx) SSL_CTX_free(ctx->ctx);
    if (ctx->ca_file) xiyuan_free(ctx->ca_file);
    if (ctx->ca_path) xiyuan_free(ctx->ca_path);
    if (ctx->cert_file) xiyuan_free(ctx->cert_file);
    if (ctx->key_file) xiyuan_free(ctx->key_file);
    if (ctx->password) xiyuan_free(ctx->password);
    if (ctx->ciphers) xiyuan_free(ctx->ciphers);
    if (ctx->sni_name) xiyuan_free(ctx->sni_name);
    xiyuan_free(ctx);
}

int xiyuan_tls_ctx_set_verify(xiyuan_tls_ctx_t *ctx, int mode) {
    if (!ctx || !ctx->ctx) return -1;
    ctx->verify_mode = mode;
    SSL_CTX_set_verify(ctx->ctx, mode, NULL);
    return 0;
}

int xiyuan_tls_ctx_set_ca(xiyuan_tls_ctx_t *ctx, const char *ca_file, const char *ca_path) {
    if (!ctx || !ctx->ctx) return -1;

    if (ca_file) {
        ctx->ca_file = xiyuan_strdup(ca_file);
        if (SSL_CTX_load_verify_locations(ctx->ctx, ca_file, ca_path) != 1) {
            XIYUAN_WARN("Failed to load CA certificates from %s", ca_file);
        }
    }

    if (ca_path) {
        ctx->ca_path = xiyuan_strdup(ca_path);
    }

    return 0;
}

int xiyuan_tls_ctx_set_cert(xiyuan_tls_ctx_t *ctx, const char *cert_file, const char *key_file, const char *password) {
    if (!ctx || !ctx->ctx) return -1;

    if (cert_file) {
        ctx->cert_file = xiyuan_strdup(cert_file);
        if (SSL_CTX_use_certificate_file(ctx->ctx, cert_file, SSL_FILETYPE_PEM) != 1) {
            XIYUAN_ERROR("Failed to load certificate from %s", cert_file);
            return -1;
        }
    }

    if (key_file) {
        ctx->key_file = xiyuan_strdup(key_file);
        SSL_CTX_set_default_passwd_cb_userdata(ctx->ctx, (void*)(password ? password : ""));

        if (SSL_CTX_use_PrivateKey_file(ctx->ctx, key_file, SSL_FILETYPE_PEM) != 1) {
            XIYUAN_ERROR("Failed to load private key from %s", key_file);
            return -1;
        }

        if (!SSL_CTX_check_private_key(ctx->ctx)) {
            XIYUAN_ERROR("Private key does not match certificate");
            return -1;
        }
    }

    return 0;
}

int xiyuan_tls_ctx_set_ciphers(xiyuan_tls_ctx_t *ctx, const char *ciphers) {
    if (!ctx || !ctx->ctx) return -1;

    if (ciphers) {
        ctx->ciphers = xiyuan_strdup(ciphers);
        if (SSL_CTX_set_cipher_list(ctx->ctx, ciphers) != 1) {
            XIYUAN_WARN("Failed to set cipher list: %s", ciphers);
        }
    }

    return 0;
}

int xiyuan_tls_ctx_set_sni(xiyuan_tls_ctx_t *ctx, const char *name) {
    if (!ctx) return -1;

    ctx->sni_enabled = true;
    if (ctx->sni_name) xiyuan_free(ctx->sni_name);
    ctx->sni_name = name ? xiyuan_strdup(name) : NULL;

    return 0;
}

/* ==================== 连接操作 ==================== */

xiyuan_tls_t* xiyuan_tls_new(xiyuan_tls_ctx_t *ctx) {
    if (!ctx || !ctx->ctx) return NULL;

    xiyuan_tls_t *tls = (xiyuan_tls_t*)xiyuan_malloc(sizeof(xiyuan_tls_t));
    if (!tls) return NULL;

    memset(tls, 0, sizeof(xiyuan_tls_t));

    tls->ctx = ctx;
    tls->ssl = SSL_new(ctx->ctx);
    tls->fd = -1;
    tls->connected = false;

    if (!tls->ssl) {
        XIYUAN_ERROR("Failed to create TLS connection");
        xiyuan_free(tls);
        return NULL;
    }

    /* 设置 SNI */
    if (ctx->sni_enabled && ctx->sni_name) {
        SSL_set_tlsext_host_name(tls->ssl, ctx->sni_name);
    }

    return tls;
}

void xiyuan_tls_free(xiyuan_tls_t *tls) {
    if (!tls) return;
    if (tls->ssl) SSL_free(tls->ssl);
    if (tls->server_name) xiyuan_free(tls->server_name);
    if (tls->cipher) xiyuan_free(tls->cipher);
    xiyuan_free(tls);
}

int xiyuan_tls_set_fd(xiyuan_tls_t *tls, int fd) {
    if (!tls || !tls->ssl || fd < 0) return -1;
    tls->fd = fd;
    SSL_set_fd(tls->ssl, fd);
    return 0;
}

int xiyuan_tls_connect(xiyuan_tls_t *tls, const char *host, int port) {
    if (!tls || !tls->ssl) return -1;

    if (host) {
        tls->server_name = xiyuan_strdup(host);
        SSL_set_tlsext_host_name(tls->ssl, host);
    }

    /* 设置主机名验证 */
    X509_VERIFY_PARAM *param = SSL_get0_param(tls->ssl);
    if (tls->ctx->verify_mode & XIYUAN_TLS_VERIFY_PEER) {
        X509_VERIFY_PARAM_set_hostflags(param, X509_V_FLAG_NO_CHECK_TIME);
        if (host) {
            X509_VERIFY_PARAM_set1_host(param, host, 0);
        }
    }

    /* 执行握手 */
    int ret = SSL_connect(tls->ssl);
    if (ret != 1) {
        int err = SSL_get_error(tls->ssl, ret);
        XIYUAN_ERROR("TLS handshake failed: %d", err);
        return err;
    }

    tls->connected = true;

    /* 获取连接信息 */
    tls->cipher = xiyuan_strdup(SSL_get_cipher(tls->ssl));
    tls->protocol_version = SSL_version(tls->ssl);

    XIYUAN_INFO("TLS connected to %s:%d, cipher: %s, version: %s",
                host, port, tls->cipher,
                xiyuan_tls_get_version_string(tls->protocol_version));

    return 0;
}

int xiyuan_tls_accept(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return -1;

    int ret = SSL_accept(tls->ssl);
    if (ret != 1) {
        int err = SSL_get_error(tls->ssl, ret);
        XIYUAN_ERROR("TLS accept failed: %d", err);
        return err;
    }

    tls->connected = true;
    tls->cipher = xiyuan_strdup(SSL_get_cipher(tls->ssl));
    tls->protocol_version = SSL_version(tls->ssl);

    return 0;
}

int xiyuan_tls_shutdown(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return -1;
    return SSL_shutdown(tls->ssl);
}

int xiyuan_tls_close(xiyuan_tls_t *tls) {
    if (!tls) return -1;
    if (tls->ssl) SSL_free(tls->ssl);
    tls->ssl = NULL;
    if (tls->fd >= 0) {
        close(tls->fd);
        tls->fd = -1;
    }
    return 0;
}

/* ==================== 数据传输 ==================== */

int xiyuan_tls_read(xiyuan_tls_t *tls, char *buf, size_t len) {
    if (!tls || !tls->ssl) return -1;

    int ret = SSL_read(tls->ssl, buf, len);
    if (ret < 0) {
        int err = SSL_get_error(tls->ssl, ret);
        if (err != SSL_ERROR_WANT_READ && err != SSL_ERROR_WANT_WRITE) {
            XIYUAN_ERROR("TLS read failed: %d", err);
        }
    }

    return ret;
}

int xiyuan_tls_write(xiyuan_tls_t *tls, const char *buf, size_t len) {
    if (!tls || !tls->ssl) return -1;

    int ret = SSL_write(tls->ssl, buf, len);
    if (ret < 0) {
        int err = SSL_get_error(tls->ssl, ret);
        if (err != SSL_ERROR_WANT_READ && err != SSL_ERROR_WANT_WRITE) {
            XIYUAN_ERROR("TLS write failed: %d", err);
        }
    }

    return ret;
}

int xiyuan_tls_pending(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return 0;
    return SSL_pending(tls->ssl);
}

/* ==================== 证书操作 ==================== */

xiyuan_tls_cert_info_t* xiyuan_tls_get_peer_cert(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return NULL;

    X509 *cert = SSL_get_peer_certificate(tls->ssl);
    if (!cert) return NULL;

    xiyuan_tls_cert_info_t *info = (xiyuan_tls_cert_info_t*)xiyuan_malloc(sizeof(xiyuan_tls_cert_info_t));
    if (!info) {
        X509_free(cert);
        return NULL;
    }

    memset(info, 0, sizeof(xiyuan_tls_cert_info_t));

    /* 获取主题 */
    char *subject = X509_NAME_oneline(X509_get_subject_name(cert), NULL, 0);
    if (subject) {
        info->subject = xiyuan_strdup(subject);
        OPENSSL_free(subject);
    }

    /* 获取颁发者 */
    char *issuer = X509_NAME_oneline(X509_get_issuer_name(cert), NULL, 0);
    if (issuer) {
        info->issuer = xiyuan_strdup(issuer);
        OPENSSL_free(issuer);
    }

    /* 获取有效期 */
    ASN1_TIME *not_before = X509_get_notBefore(cert);
    ASN1_TIME *not_after = X509_get_notAfter(cert);
    if (not_before) {
        info->not_before = xiyuan_strdup((const char*)not_before->data);
    }
    if (not_after) {
        info->not_after = xiyuan_strdup((const char*)not_after->data);
    }

    /* 获取序列号 */
    ASN1_INTEGER *serial = X509_get_serialNumber(cert);
    if (serial) {
        char buf[64];
        snprintf(buf, sizeof(buf), "%lu", (unsigned long)ASN1_INTEGER_get(serial));
        info->serial = xiyuan_strdup(buf);
    }

    /* 获取密钥信息 */
    EVP_PKEY *pkey = X509_get0_pubkey(cert);
    if (pkey) {
        info->key_bits = EVP_PKEY_bits(pkey);
        info->key_type = EVP_PKEY_base_id(pkey);
    }

    /* 计算指纹 */
    unsigned char md[32];
    unsigned int md_len;
    if (X509_digest(cert, EVP_sha256(), md, &md_len)) {
        char *fp = (char*)xiyuan_malloc(md_len * 3 + 1);
        char *dst = fp;
        for (unsigned int i = 0; i < md_len; i++) {
            sprintf(dst, "%02X:", md[i]);
            dst += 3;
        }
        fp[md_len * 3 - 1] = '\0';
        info->fingerprint = fp;
    }

    X509_free(cert);
    return info;
}

void xiyuan_tls_free_cert_info(xiyuan_tls_cert_info_t *info) {
    if (!info) return;
    if (info->subject) xiyuan_free(info->subject);
    if (info->issuer) xiyuan_free(info->issuer);
    if (info->serial) xiyuan_free(info->serial);
    if (info->not_before) xiyuan_free(info->not_before);
    if (info->not_after) xiyuan_free(info->not_after);
    if (info->fingerprint) xiyuan_free(info->fingerprint);
    xiyuan_free(info);
}

bool xiyuan_tls_verify_cert(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return false;
    return SSL_get_verify_result(tls->ssl) == X509_V_OK;
}

/* ==================== 连接状态 ==================== */

bool xiyuan_tls_is_established(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return false;
    return SSL_is_init_finished(tls->ssl);
}

const char* xiyuan_tls_get_cipher(xiyuan_tls_t *tls) {
    if (!tls) return NULL;
    return tls->cipher;
}

int xiyuan_tls_get_protocol_version(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return 0;
    return SSL_version(tls->ssl);
}

const char* xiyuan_tls_get_version_string(int version) {
    switch (version) {
        case SSL3_VERSION: return "SSLv3";
        case TLS1_VERSION: return "TLS 1.0";
        case TLS1_1_VERSION: return "TLS 1.1";
        case TLS1_2_VERSION: return "TLS 1.2";
        case TLS1_3_VERSION: return "TLS 1.3";
        default: return "Unknown";
    }
}

/* ==================== 错误处理 ==================== */

const char* xiyuan_tls_get_error_string(int err) {
    return ERR_reason_error_string(err);
}

int xiyuan_tls_get_error(xiyuan_tls_t *tls) {
    if (!tls || !tls->ssl) return 0;
    return ERR_get_error();
}

/* ==================== 工具函数 ==================== */

char* xiyuan_tls_compute_fingerprint(const char *data, size_t len, const char *algo) {
    unsigned char md[EVP_MAX_MD_SIZE];
    unsigned int md_len;
    const EVP_MD *digest;

    if (strcmp(algo, "sha256") == 0) {
        digest = EVP_sha256();
    } else if (strcmp(algo, "sha1") == 0) {
        digest = EVP_sha1();
    } else if (strcmp(algo, "md5") == 0) {
        digest = EVP_md5();
    } else {
        return NULL;
    }

    if (!EVP_Digest(data, len, md, &md_len, digest, NULL)) {
        return NULL;
    }

    char *result = (char*)xiyuan_malloc(md_len * 3 + 1);
    char *dst = result;
    for (unsigned int i = 0; i < md_len; i++) {
        sprintf(dst, "%02X:", md[i]);
        dst += 3;
    }
    result[md_len * 3 - 1] = '\0';

    return result;
}

int xiyuan_tls_random_bytes(char *buf, size_t len) {
    return RAND_bytes((unsigned char*)buf, len) == 1 ? 0 : -1;
}
