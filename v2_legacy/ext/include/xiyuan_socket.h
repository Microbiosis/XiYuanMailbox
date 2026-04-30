/**
 * @file xiyyuan_socket.h
 * @brief XiYuan Mailbox Network I/O Extension Header
 */

#ifndef XIYUAN_SOCKET_H
#define XIYUAN_SOCKET_H

/* XiYuan core - includes Lua headers */
#include "xiyuan.h"

/* System headers */
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#include <sys/un.h>
#include <netdb.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>

/* Socket types */
typedef enum {
    XIYUAN_SOCK_STREAM = SOCK_STREAM,  /* TCP */
    XIYUAN_SOCK_DGRAM  = SOCK_DGRAM,   /* UDP */
} xiyuan_socket_type_t;

/* Socket address families */
typedef enum {
    XIYUAN_AF_INET  = AF_INET,   /* IPv4 */
    XIYUAN_AF_INET6 = AF_INET6,  /* IPv6 */
    XIYUAN_AF_UNIX  = AF_UNIX,   /* Unix Domain */
} xiyuan_socket_family_t;

/* XiYuan Socket object */
typedef struct xiyuan_socket_s {
    int fd;                     /* File descriptor */
    int domain;                 /* Address family */
    int type;                   /* Socket type */
    int protocol;               /* Protocol */
    bool blocking;              /* Blocking mode */
    bool reusable;              /* Address reuse */
    int timeout_ms;             /* Timeout in milliseconds */
    char *local_addr;           /* Local address */
    int local_port;             /* Local port */
    char *remote_addr;          /* Remote address */
    int remote_port;            /* Remote port */
} xiyuan_socket_t;

/* Socket options */
typedef enum {
    XIYUAN_SOCK_OPT_REUSEADDR = 1,
    XIYUAN_SOCK_OPT_REUSEPORT,
    XIYUAN_SOCK_OPT_KEEPALIVE,
    XIYUAN_SOCK_OPT_NODELAY,
    XIYUAN_SOCK_OPT_LINGER,
    XIYUAN_SOCK_OPT_RCVBUF,
    XIYUAN_SOCK_OPT_SNDBUF,
    XIYUAN_SOCK_OPT_RCVTIMEO,
    XIYUAN_SOCK_OPT_SNDTIMEO,
} xiyuan_socket_option_t;

/* XiYuan Address object */
typedef struct xiyuan_addr_s {
    int family;                 /* Address family */
    char *host;                 /* Hostname/IP */
    int port;                   /* Port */
    union {
        struct sockaddr_in  sin;     /* IPv4 */
        struct sockaddr_in6 sin6;    /* IPv6 */
        struct sockaddr_un sun;      /* Unix */
    } addr;
    socklen_t addrlen;          /* Address length */
} xiyuan_addr_t;

/* API declarations */
XIYUAN_API xiyuan_socket_t* xiyuan_socket_create(int domain, int type, int protocol);
XIYUAN_API void xiyuan_socket_destroy(xiyuan_socket_t *sock);
XIYUAN_API int xiyuan_socket_set_option(xiyuan_socket_t *sock, int opt, int value);
XIYUAN_API int xiyuan_socket_set_timeout(xiyuan_socket_t *sock, int timeout_ms);
XIYUAN_API int xiyuan_socket_bind(xiyuan_socket_t *sock, const char *host, int port);
XIYUAN_API int xiyuan_socket_listen(xiyuan_socket_t *sock, int backlog);
XIYUAN_API xiyuan_socket_t* xiyuan_socket_accept(xiyuan_socket_t *sock, char **client_ip, int *client_port);
XIYUAN_API int xiyuan_socket_connect(xiyuan_socket_t *sock, const char *host, int port);
XIYUAN_API int xiyuan_socket_connect_async(xiyuan_socket_t *sock, const char *host, int port);
XIYUAN_API int xiyuan_socket_shutdown(xiyuan_socket_t *sock, int how);
XIYUAN_API int xiyuan_socket_close(xiyuan_socket_t *sock);
XIYUAN_API int xiyuan_socket_send(xiyuan_socket_t *sock, const char *data, size_t len);
XIYUAN_API int xiyuan_socket_recv(xiyuan_socket_t *sock, char *buf, size_t len);
XIYUAN_API int xiyuan_socket_send_all(xiyuan_socket_t *sock, const char *data, size_t len);
XIYUAN_API int xiyuan_socket_recv_until(xiyuan_socket_t *sock, char *buf, size_t len, const char *delimiter);
XIYUAN_API int xiyuan_socket_pending(xiyuan_socket_t *sock);
XIYUAN_API bool xiyuan_socket_is_connected(xiyuan_socket_t *sock);
XIYUAN_API int xiyuan_socket_get_error(xiyuan_socket_t *sock);

/* Address resolution */
XIYUAN_API xiyuan_addr_t* xiyuan_addr_create(const char *host, int port, int family);
XIYUAN_API void xiyuan_addr_destroy(xiyuan_addr_t *addr);
XIYUAN_API int xiyuan_resolve(const char *hostname, char *ip, size_t ip_len);
XIYUAN_API int xiyuan_get_local_addr(xiyuan_socket_t *sock, char *ip, size_t ip_len, int *port);
XIYUAN_API int xiyuan_get_remote_addr(xiyuan_socket_t *sock, char *ip, size_t ip_len, int *port);

/* Lua registration */
XIYUAN_API int luaopen_xiyuan_socket(struct lua_State *L);

#endif /* XIYUAN_SOCKET_H */
