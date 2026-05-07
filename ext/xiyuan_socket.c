/*
xiyuan_socket.c - XiYuan Socket Module

汐源邮箱 - 潮汐之源，连接无限

提供跨平台 socket 封装，支持 TCP/UDP/Unix Domain Socket。
*/

#include "xiyuan.h"

#ifdef XIYUAN_PLATFORM_WINDOWS
    #include <winsock2.h>
    #include <ws2tcpip.h>
    #include <windows.h>
    #include <io.h>
    #pragma comment(lib, "ws2_32.lib")
    typedef SSIZE_T ssize_t;
#else
    #include <sys/types.h>
    #include <sys/socket.h>
    #include <sys/time.h>
    #include <netinet/in.h>
    #include <netinet/tcp.h>
    #include <arpa/inet.h>
    #include <unistd.h>
    #include <fcntl.h>
    #include <netdb.h>
#endif
#include <errno.h>

#define SOCKET_MODULE_NAME "ext.bindings.socket"

#ifndef AF_UNIX
#define AF_UNIX 1
#endif

/* Socket wrapper object */
typedef struct {
#ifdef XIYUAN_PLATFORM_WINDOWS
    SOCKET fd;
#else
    int fd;
#endif
    int domain;      /* AF_INET, AF_INET6, AF_UNIX */
    int type;        /* SOCK_STREAM, SOCK_DGRAM */
    int protocol;
    int blocking;
    int timeout;     /* milliseconds, 0 = infinite */
} xiyuan_socket_t;

/* Forward declarations */
static int socket_create(lua_State* L);
static int socket_connect(lua_State* L);
static int socket_bind(lua_State* L);
static int socket_listen(lua_State* L);
static int socket_accept(lua_State* L);
static int socket_send(lua_State* L);
static int socket_recv(lua_State* L);
static int socket_close(lua_State* L);
static int socket_setopt(lua_State* L);
static int socket_getopt(lua_State* L);
static int socket_fileno(lua_State* L);
static int socket_gc(lua_State* L);
static int socket_tostring(lua_State* L);

/* Module functions */
static const luaL_Reg socket_functions[] = {
    {"create", socket_create},
    {"connect", socket_connect},
    {"bind", socket_bind},
    {"listen", socket_listen},
    {"accept", socket_accept},
    {NULL, NULL}
};

/* Socket methods */
static const luaL_Reg socket_methods[] = {
    {"connect", socket_connect},
    {"bind", socket_bind},
    {"listen", socket_listen},
    {"accept", socket_accept},
    {"send", socket_send},
    {"recv", socket_recv},
    {"close", socket_close},
    {"setopt", socket_setopt},
    {"getopt", socket_getopt},
    {"fileno", socket_fileno},
    {"__gc", socket_gc},
    {"__tostring", socket_tostring},
    {NULL, NULL}
};

/* Push socket object */
static int push_socket(lua_State* L, int fd, int domain, int type, int protocol) {
    xiyuan_socket_t* s = (xiyuan_socket_t*)lua_newuserdata(L, sizeof(xiyuan_socket_t));
    s->fd = fd;
    s->domain = domain;
    s->type = type;
    s->protocol = protocol;
    s->blocking = 1;
    s->timeout = 0;

    xiyuan_new_metatable(L, SOCKET_MODULE_NAME);
    lua_setmetatable(L, -2);

    return 1;
}

/* Get socket from stack */
static xiyuan_socket_t* getsocket(lua_State* L, int idx) {
    xiyuan_socket_t* s = (xiyuan_socket_t*)luaL_checkudata(L, idx, SOCKET_MODULE_NAME);
    if (!s || s->fd < 0) {
        luaL_error(L, "closed socket");
        return NULL;
    }
    return s;
}

/* Set socket to non-blocking */
static int set_nonblocking(int fd) {
#ifdef XIYUAN_PLATFORM_WINDOWS
    unsigned long mode = 1;
    return ioctlsocket(fd, FIONBIO, &mode);
#else
    int flags = fcntl(fd, F_GETFL, 0);
    return fcntl(fd, F_SETFL, flags | O_NONBLOCK);
#endif
}

/* Create socket */
static int socket_create(lua_State* L) {
    const char* domain_str = luaL_optstring(L, 1, "tcp");
    const char* type_str = luaL_optstring(L, 2, "stream");

    int domain = AF_INET;
    if (strcmp(domain_str, "unix") == 0) domain = AF_UNIX;
    else if (strcmp(domain_str, "ipv6") == 0) domain = AF_INET6;

    int type = SOCK_STREAM;
    if (strcmp(type_str, "dgram") == 0) type = SOCK_DGRAM;

    int fd = socket(domain, type, 0);
    if (fd < 0) {
        return luaL_error(L, "failed to create socket: %s", strerror(errno));
    }

    /* 强制非阻塞 I/O：遇 EAGAIN 返回 nil + "want_read"/"want_write"
       交由 Lua 层协程调度器通过 coroutine.yield() 挂起等待 */
    set_nonblocking(fd);

    return push_socket(L, fd, domain, type, 0);
}

/* Connect */
static int socket_connect(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    const char* host = luaL_checkstring(L, 2);
    uint16_t port = (uint16_t)luaL_checkinteger(L, 3);

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);

    if (inet_pton(AF_INET, host, &addr.sin_addr) <= 0) {
        /* Try resolve hostname */
        struct hostent* he = gethostbyname(host);
        if (!he) {
            return luaL_error(L, "failed to resolve host: %s", hstrerror(h_errno));
        }
        memcpy(&addr.sin_addr, he->h_addr_list[0], he->h_length);
    }

    int ret = connect(s->fd, (struct sockaddr*)&addr, sizeof(addr));
    if (ret < 0 && errno != EINPROGRESS) {
        return luaL_error(L, "connect failed: %s", strerror(errno));
    }

    lua_pushboolean(L, 1);
    return 1;
}

/* Bind */
static int socket_bind(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    const char* host = luaL_optstring(L, 2, "0.0.0.0");
    uint16_t port = (uint16_t)luaL_checkinteger(L, 3);

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);
    inet_pton(AF_INET, host, &addr.sin_addr);

    int ret = bind(s->fd, (struct sockaddr*)&addr, sizeof(addr));
    if (ret < 0) {
        return luaL_error(L, "bind failed: %s", strerror(errno));
    }

    lua_pushboolean(L, 1);
    return 1;
}

/* Listen */
static int socket_listen(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    int backlog = luaL_optinteger(L, 2, 128);

    int ret = listen(s->fd, backlog);
    if (ret < 0) {
        return luaL_error(L, "listen failed: %s", strerror(errno));
    }

    lua_pushboolean(L, 1);
    return 1;
}

/* Accept */
static int socket_accept(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    struct sockaddr_in addr;
    socklen_t addrlen = sizeof(addr);

    int fd = accept(s->fd, (struct sockaddr*)&addr, &addrlen);
    if (fd < 0) {
        return luaL_error(L, "accept failed: %s", strerror(errno));
    }

    return push_socket(L, fd, s->domain, s->type, s->protocol);
}

/* Send */
static int socket_send(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    size_t len;
    const char* data = luaL_checklstring(L, 2, &len);
    int flags = luaL_optinteger(L, 3, 0);

    ssize_t ret = send(s->fd, data, len, flags);
    if (ret < 0) {
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            lua_pushnil(L);
            lua_pushstring(L, "want_write");
            return 2;
        }
        return luaL_error(L, "send failed: %s", strerror(errno));
    }

    lua_pushinteger(L, ret);
    return 1;
}

/* Receive */
static int socket_recv(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    size_t len = luaL_optinteger(L, 2, 4096);
    int flags = luaL_optinteger(L, 3, 0);

    char* buf = (char*)XIYUAN_ALLOC(len);
    if (!buf) {
        return luaL_error(L, "out of memory");
    }

    ssize_t ret = recv(s->fd, buf, len, flags);
    if (ret < 0) {
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            XIYUAN_FREE(buf);
            lua_pushnil(L);
            lua_pushstring(L, "want_read");
            return 2;
        }
        XIYUAN_FREE(buf);
        return luaL_error(L, "recv failed: %s", strerror(errno));
    }

    if (ret == 0) {
        XIYUAN_FREE(buf);
        lua_pushnil(L);
        return 1;
    }

    lua_pushlstring(L, buf, ret);
    XIYUAN_FREE(buf);
    return 1;
}

/* Close */
static int socket_close(lua_State* L) {
    xiyuan_socket_t* s = (xiyuan_socket_t*)luaL_checkudata(L, 1, SOCKET_MODULE_NAME);
    if (s && s->fd >= 0) {
#ifdef XIYUAN_PLATFORM_WINDOWS
        closesocket(s->fd);
#else
        close(s->fd);
#endif
        s->fd = -1;
    }
    lua_pushboolean(L, 1);
    return 1;
}

/* Set option */
static int socket_setopt(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    const char* opt = luaL_checkstring(L, 2);
    int value = luaL_checkinteger(L, 3);

    if (strcmp(opt, "reuseaddr") == 0) {
        int yes = 1;
        setsockopt(s->fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
    } else if (strcmp(opt, "nodelay") == 0) {
        setsockopt(s->fd, IPPROTO_TCP, TCP_NODELAY, &value, sizeof(value));
    } else if (strcmp(opt, "timeout") == 0) {
        s->timeout = value;
#ifdef XIYUAN_PLATFORM_WINDOWS
        DWORD tv = (DWORD)(uint32_t)(value > 0 ? value : 0);
        setsockopt(s->fd, SOL_SOCKET, SO_RCVTIMEO, (const char*)&tv, sizeof(tv));
        setsockopt(s->fd, SOL_SOCKET, SO_SNDTIMEO, (const char*)&tv, sizeof(tv));
#else
        struct timeval tv;
        tv.tv_sec = (time_t)(value / 1000);
        tv.tv_usec = (suseconds_t)((value % 1000) * 1000);
        setsockopt(s->fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(s->fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
#endif
    }

    lua_pushboolean(L, 1);
    return 1;
}

/* Get option */
static int socket_getopt(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    const char* opt = luaL_checkstring(L, 2);

    if (strcmp(opt, "timeout") == 0) {
        lua_pushinteger(L, s->timeout);
    } else {
        lua_pushnil(L);
    }

    return 1;
}

/* Get file descriptor */
static int socket_fileno(lua_State* L) {
    xiyuan_socket_t* s = getsocket(L, 1);
    if (!s) return 0;

    lua_pushinteger(L, s->fd);
    return 1;
}

/* Garbage collector */
static int socket_gc(lua_State* L) {
    return socket_close(L);
}

/* tostring */
static int socket_tostring(lua_State* L) {
    xiyuan_socket_t* s = (xiyuan_socket_t*)luaL_checkudata(L, 1, SOCKET_MODULE_NAME);
    lua_pushfstring(L, "socket: %d", s ? s->fd : -1);
    return 1;
}

/* Module entry point */
int luaopen_xiyuan_socket(lua_State* L) {
    /* Initialize WSA on Windows */
#ifdef XIYUAN_PLATFORM_WINDOWS
    WSADATA wsa;
    WSAStartup(MAKEWORD(2, 2), &wsa);
#endif

    luaL_newlibtable(L, socket_functions);
    luaL_setfuncs(L, socket_functions, 0);
    return 1;
}
