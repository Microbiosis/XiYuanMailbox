/**
 * @file xiyuan_socket.c
 * @brief 汐源邮箱网络 I/O 扩展实现
 */

#include "xiyuan_socket.h"
#include <fcntl.h>
#include <unistd.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <sys/ioctl.h>

/* ==================== Socket 创建与销毁 ==================== */

/**
 * @brief 创建 Socket
 */
xiyuan_socket_t* xiyuan_socket_create(int domain, int type, int protocol) {
    xiyuan_socket_t *sock = (xiyuan_socket_t*)xiyuan_malloc(sizeof(xiyuan_socket_t));
    if (!sock) {
        XIYUAN_ERROR("Failed to allocate socket");
        return NULL;
    }

    sock->fd = socket(domain, type, protocol);
    if (sock->fd < 0) {
        XIYUAN_ERROR("Failed to create socket: %s", strerror(errno));
        xiyuan_free(sock);
        return NULL;
    }

    sock->domain = domain;
    sock->type = type;
    sock->protocol = protocol;
    sock->blocking = true;
    sock->reusable = false;
    sock->timeout_ms = -1;  /* 默认无限等待 */
    sock->local_addr = NULL;
    sock->local_port = 0;
    sock->remote_addr = NULL;
    sock->remote_port = 0;

    XIYUAN_DEBUG("Socket created: fd=%d", sock->fd);
    return sock;
}

/**
 * @brief 销毁 Socket
 */
void xiyuan_socket_destroy(xiyuan_socket_t *sock) {
    if (!sock) return;

    if (sock->fd >= 0) {
        close(sock->fd);
    }
    if (sock->local_addr) xiyuan_free(sock->local_addr);
    if (sock->remote_addr) xiyuan_free(sock->remote_addr);
    xiyuan_free(sock);
}

/* ==================== Socket 选项 ==================== */

/**
 * @brief 设置 Socket 选项
 */
int xiyuan_socket_set_option(xiyuan_socket_t *sock, int opt, int value) {
    int ret;
    int fd = sock->fd;

    switch (opt) {
        case XIYUAN_SOCK_OPT_REUSEADDR:
            ret = setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &value, sizeof(value));
            if (ret == 0) sock->reusable = (value != 0);
            break;

        case XIYUAN_SOCK_OPT_REUSEPORT:
#ifdef SO_REUSEPORT
            ret = setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &value, sizeof(value));
#else
            ret = -1;
            errno = ENOPROTOOPT;
#endif
            break;

        case XIYUAN_SOCK_OPT_KEEPALIVE:
            ret = setsockopt(fd, SOL_SOCKET, SO_KEEPALIVE, &value, sizeof(value));
            break;

        case XIYUAN_SOCK_OPT_NODELAY:
#ifdef TCP_NODELAY
            ret = setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &value, sizeof(value));
#else
            ret = -1;
            errno = ENOPROTOOPT;
#endif
            break;

        case XIYUAN_SOCK_OPT_LINGER: {
            struct linger li;
            li.l_onoff = value ? 1 : 0;
            li.l_linger = value;
            ret = setsockopt(fd, SOL_SOCKET, SO_LINGER, &li, sizeof(li));
            break;
        }

        default:
            errno = ENOPROTOOPT;
            ret = -1;
            break;
    }

    if (ret < 0) {
        XIYUAN_ERROR("Failed to set socket option: %s", strerror(errno));
    }
    return ret;
}

/**
 * @brief 设置超时
 */
int xiyuan_socket_set_timeout(xiyuan_socket_t *sock, int timeout_ms) {
    int fd = sock->fd;
    struct timeval tv;

    tv.tv_sec = timeout_ms / 1000;
    tv.tv_usec = (timeout_ms % 1000) * 1000;

    if (setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv)) < 0) {
        XIYUAN_ERROR("Failed to set receive timeout: %s", strerror(errno));
        return -1;
    }

    if (setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv)) < 0) {
        XIYUAN_ERROR("Failed to set send timeout: %s", strerror(errno));
        return -1;
    }

    sock->timeout_ms = timeout_ms;
    return 0;
}

/* ==================== 地址解析 ==================== */

/**
 * @brief 创建地址
 */
xiyuan_addr_t* xiyuan_addr_create(const char *host, int port, int family) {
    xiyuan_addr_t *addr = (xiyuan_addr_t*)xiyuan_malloc(sizeof(xiyuan_addr_t));
    if (!addr) return NULL;

    memset(addr, 0, sizeof(xiyuan_addr_t));
    addr->family = family;
    addr->port = port;
    addr->host = host ? xiyuan_strdup(host) : NULL;

    if (family == AF_INET) {
        addr->addr.sin.sin_family = AF_INET;
        addr->addr.sin.sin_port = htons(port);
        if (host) {
            if (inet_pton(AF_INET, host, &addr->addr.sin.sin_addr) <= 0) {
                /* Need to resolve hostname */
                struct hostent *he = gethostbyname(host);
                if (he) {
                    memcpy(&addr->addr.sin.sin_addr, he->h_addr_list[0], he->h_length);
                } else {
                    xiyuan_free(addr);
                    return NULL;
                }
            }
        } else {
            addr->addr.sin.sin_addr.s_addr = INADDR_ANY;
        }
        addr->addrlen = sizeof(struct sockaddr_in);
    } else if (family == AF_INET6) {
        addr->addr.sin6.sin6_family = AF_INET6;
        addr->addr.sin6.sin6_port = htons(port);
        if (host) {
            inet_pton(AF_INET6, host, &addr->addr.sin6.sin6_addr);
        } else {
            addr->addr.sin6.sin6_addr = in6addr_any;
        }
        addr->addrlen = sizeof(struct sockaddr_in6);
    }

    return addr;
}

/**
 * @brief 销毁地址
 */
void xiyuan_addr_destroy(xiyuan_addr_t *addr) {
    if (!addr) return;
    if (addr->host) xiyuan_free(addr->host);
    xiyuan_free(addr);
}

/**
 * @brief 解析主机名
 */
int xiyuan_resolve(const char *hostname, char *ip, size_t ip_len) {
    struct hostent *he;
    struct in_addr **addr_list;

    if (!hostname || !ip) return -1;

    he = gethostbyname(hostname);
    if (!he) return -1;

    addr_list = (struct in_addr**)he->h_addr_list;
    if (!addr_list[0]) return -1;

    xiyuan_strncpy(ip, inet_ntoa(*addr_list[0]), ip_len - 1);
    ip[ip_len - 1] = '\0';
    return 0;
}

/* ==================== Socket 操作 ==================== */

/**
 * @brief 绑定地址
 */
int xiyuan_socket_bind(xiyuan_socket_t *sock, const char *host, int port) {
    int ret;
    int reuse = 1;

    /* 设置地址重用 */
    setsockopt(sock->fd, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse));

    if (sock->domain == AF_INET) {
        struct sockaddr_in addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_port = htons(port);

        if (host) {
            inet_pton(AF_INET, host, &addr.sin_addr);
        } else {
            addr.sin_addr.s_addr = INADDR_ANY;
        }

        ret = bind(sock->fd, (struct sockaddr*)&addr, sizeof(addr));
    } else if (sock->domain == AF_INET6) {
        struct sockaddr_in6 addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin6_family = AF_INET6;
        addr.sin6_port = htons(port);

        if (host) {
            inet_pton(AF_INET6, host, &addr.sin6_addr);
        } else {
            addr.sin6_addr = in6addr_any;
        }

        ret = bind(sock->fd, (struct sockaddr*)&addr, sizeof(addr));
    } else {
        errno = EAFNOSUPPORT;
        ret = -1;
    }

    if (ret < 0) {
        XIYUAN_ERROR("Failed to bind socket: %s", strerror(errno));
    } else {
        XIYUAN_DEBUG("Socket bound to %s:%d", host ? host : "0.0.0.0", port);
    }
    return ret;
}

/**
 * @brief 监听连接
 */
int xiyuan_socket_listen(xiyuan_socket_t *sock, int backlog) {
    int ret = listen(sock->fd, backlog > 0 ? backlog : 128);
    if (ret < 0) {
        XIYUAN_ERROR("Failed to listen: %s", strerror(errno));
    } else {
        XIYUAN_DEBUG("Socket listening, backlog=%d", backlog);
    }
    return ret;
}

/**
 * @brief 接受连接
 */
xiyuan_socket_t* xiyuan_socket_accept(xiyuan_socket_t *sock, char **client_ip, int *client_port) {
    xiyuan_socket_t *client;
    struct sockaddr_in addr;
    socklen_t addrlen = sizeof(addr);

    client = (xiyuan_socket_t*)xiyuan_malloc(sizeof(xiyuan_socket_t));
    if (!client) return NULL;

    memset(client, 0, sizeof(xiyuan_socket_t));
    client->fd = accept(sock->fd, (struct sockaddr*)&addr, &addrlen);

    if (client->fd < 0) {
        XIYUAN_ERROR("Failed to accept: %s", strerror(errno));
        xiyuan_free(client);
        return NULL;
    }

    client->domain = sock->domain;
    client->type = sock->type;
    client->protocol = sock->protocol;
    client->blocking = sock->blocking;
    client->timeout_ms = sock->timeout_ms;

    if (client_ip) {
        *client_ip = xiyuan_strdup(inet_ntoa(addr.sin_addr));
    }
    if (client_port) {
        *client_port = ntohs(addr.sin_port);
    }

    XIYUAN_DEBUG("Accepted connection from %s:%d, fd=%d",
                 inet_ntoa(addr.sin_addr), ntohs(addr.sin_port), client->fd);
    return client;
}

/**
 * @brief 连接服务器
 */
int xiyuan_socket_connect(xiyuan_socket_t *sock, const char *host, int port) {
    int ret;

    if (sock->domain == AF_INET) {
        struct sockaddr_in addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_port = htons(port);

        if (inet_pton(AF_INET, host, &addr.sin_addr) <= 0) {
            /* 解析主机名 */
            if (xiyuan_resolve(host, (char*)&addr.sin_addr, sizeof(addr.sin_addr)) < 0) {
                XIYUAN_ERROR("Failed to resolve host: %s", host);
                return -1;
            }
        }

        ret = connect(sock->fd, (struct sockaddr*)&addr, sizeof(addr));
    } else if (sock->domain == AF_INET6) {
        struct sockaddr_in6 addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin6_family = AF_INET6;
        addr.sin6_port = htons(port);
        inet_pton(AF_INET6, host, &addr.sin6_addr);

        ret = connect(sock->fd, (struct sockaddr*)&addr, sizeof(addr));
    } else {
        errno = EAFNOSUPPORT;
        return -1;
    }

    if (ret < 0) {
        XIYUAN_ERROR("Failed to connect to %s:%d: %s", host, port, strerror(errno));
    } else {
        sock->remote_addr = xiyuan_strdup(host);
        sock->remote_port = port;
        XIYUAN_DEBUG("Connected to %s:%d", host, port);
    }
    return ret;
}

/**
 * @brief 关闭连接
 */
int xiyuan_socket_shutdown(xiyuan_socket_t *sock, int how) {
    return shutdown(sock->fd, how);
}

/**
 * @brief 关闭 Socket
 */
int xiyuan_socket_close(xiyuan_socket_t *sock) {
    if (!sock) return 0;
    int ret = close(sock->fd);
    sock->fd = -1;
    return ret;
}

/* ==================== 数据传输 ==================== */

/**
 * @brief 发送数据
 */
int xiyuan_socket_send(xiyuan_socket_t *sock, const char *data, size_t len) {
    int ret = send(sock->fd, data, len, 0);
    if (ret < 0) {
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            return 0;  /* 资源暂时不可用 */
        }
        XIYUAN_ERROR("Failed to send: %s", strerror(errno));
    }
    return ret;
}

/**
 * @brief 接收数据
 */
int xiyuan_socket_recv(xiyuan_socket_t *sock, char *buf, size_t len) {
    int ret = recv(sock->fd, buf, len, 0);
    if (ret < 0) {
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            return 0;  /* 资源暂时不可用 */
        }
        XIYUAN_ERROR("Failed to recv: %s", strerror(errno));
    }
    return ret;
}

/**
 * @brief 发送所有数据
 */
int xiyuan_socket_send_all(xiyuan_socket_t *sock, const char *data, size_t len) {
    size_t sent = 0;
    int ret;

    while (sent < len) {
        ret = send(sock->fd, data + sent, len - sent, 0);
        if (ret < 0) {
            if (errno == EAGAIN || errno == EWOULDBLOCK) {
                continue;
            }
            return -1;
        }
        sent += ret;
    }
    return sent;
}

/**
 * @brief 接收数据直到分隔符
 */
int xiyuan_socket_recv_until(xiyuan_socket_t *sock, char *buf, size_t len, const char *delimiter) {
    size_t pos = 0;
    size_t delim_len = xiyuan_strlen(delimiter);
    int ret;

    while (pos < len - 1) {
        ret = recv(sock->fd, buf + pos, 1, 0);
        if (ret <= 0) {
            return ret;
        }

        /* 检查分隔符 */
        if (pos >= delim_len - 1) {
            if (xiyuan_strncmp(buf + pos - delim_len + 1, delimiter, delim_len) == 0) {
                buf[pos + 1] = '\0';
                return pos + 1;
            }
        }
        pos++;
    }

    buf[pos] = '\0';
    return pos;
}

/**
 * @brief 检查是否有数据可读
 */
int xiyuan_socket_pending(xiyuan_socket_t *sock) {
    int n = 0;
    if (ioctl(sock->fd, FIONREAD, &n) < 0) {
        return -1;
    }
    return n;
}

/**
 * @brief 检查是否已连接
 */
bool xiyuan_socket_is_connected(xiyuan_socket_t *sock) {
    char buf[1];
    int ret = recv(sock->fd, buf, 1, MSG_PEEK);
    if (ret == 0) {
        return false;  /* 连接已关闭 */
    }
    if (ret < 0 && errno != EAGAIN && errno != EWOULDBLOCK) {
        return false;  /* 发生错误 */
    }
    return true;
}

/**
 * @brief 获取错误码
 */
int xiyuan_socket_get_error(xiyuan_socket_t *sock) {
    int err = 0;
    socklen_t len = sizeof(err);
    getsockopt(sock->fd, SOL_SOCKET, SO_ERROR, &err, &len);
    return err;
}

/* ==================== 地址获取 ==================== */

int xiyuan_get_local_addr(xiyuan_socket_t *sock, char *ip, size_t ip_len, int *port) {
    struct sockaddr_in addr;
    socklen_t addrlen = sizeof(addr);

    if (getsockname(sock->fd, (struct sockaddr*)&addr, &addrlen) < 0) {
        return -1;
    }

    if (ip) {
        xiyuan_strncpy(ip, inet_ntoa(addr.sin_addr), ip_len - 1);
        ip[ip_len - 1] = '\0';
    }
    if (port) {
        *port = ntohs(addr.sin_port);
    }
    return 0;
}

int xiyuan_get_remote_addr(xiyuan_socket_t *sock, char *ip, size_t ip_len, int *port) {
    struct sockaddr_in addr;
    socklen_t addrlen = sizeof(addr);

    if (getpeername(sock->fd, (struct sockaddr*)&addr, &addrlen) < 0) {
        return -1;
    }

    if (ip) {
        xiyuan_strncpy(ip, inet_ntoa(addr.sin_addr), ip_len - 1);
        ip[ip_len - 1] = '\0';
    }
    if (port) {
        *port = ntohs(addr.sin_port);
    }
    return 0;
}
