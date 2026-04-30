/*
 * xiyyuan_dns.c - XiYuan Mailbox DNS Resolution Extension
 *
 * Provides async DNS resolution and caching
 */

#include "xiyuan.h"
#include <arpa/inet.h>
#include <netdb.h>
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <netinet/in.h>
#include <unistd.h>
#include <poll.h>
#include <signal.h>
#include <time.h>

/* ==================== 类型定义 ==================== */

typedef struct xiyuan_dns_cache_entry {
    char hostname[256];
    char ip[46];
    int family;           /* AF_INET or AF_INET6 */
    time_t expires;       /* 过期时间 */
    int refcount;         /* 引用计数 */
} xiyuan_dns_cache_entry;

typedef struct xiyuan_dns_resolver {
    char hostname[256];
    int port;
    int family;           /* AF_UNSPEC, AF_INET, or AF_INET6 */
    struct addrinfo hints;
    int timeout_ms;
} xiyuan_dns_resolver;

/* ==================== DNS 解析 ==================== */

static int lxiyuan_dns_resolve(lua_State *L) {
    const char *hostname = luaL_checkstring(L, 1);
    int port = 0;
    int family = AF_UNSPEC;
    int timeout_ms = 5000;

    if (lua_gettop(L) >= 2) {
        if (lua_isnumber(L, 2)) {
            port = (int)lua_tonumber(L, 2);
        } else if (lua_isstring(L, 2)) {
            /* 第二参数是选项表 */
            lua_getfield(L, 2, "port");
            if (lua_isnumber(L, -1)) port = (int)lua_tonumber(L, -1);
            lua_pop(L, 1);

            lua_getfield(L, 2, "family");
            if (lua_isstring(L, -1)) {
                const char *f = lua_tostring(L, -1);
                if (strcmp(f, "ipv4") == 0) family = AF_INET;
                else if (strcmp(f, "ipv6") == 0) family = AF_INET6;
            }
            lua_pop(L, 1);

            lua_getfield(L, 2, "timeout");
            if (lua_isnumber(L, -1)) timeout_ms = (int)lua_tonumber(L, -1);
            lua_pop(L, 1);
        }
    }

    struct addrinfo hints, *res, *rp;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = family;
    hints.ai_socktype = SOCK_STREAM;

    int err = getaddrinfo(hostname, port > 0 ? "80" : NULL, &hints, &res);
    if (err != 0) {
        lua_pushnil(L);
        lua_pushstring(L, gai_strerror(err));
        return 2;
    }

    /* 创建结果表 */
    lua_newtable(L);

    int idx = 1;
    for (rp = res; rp != NULL; rp = rp->ai_next) {
        lua_newtable(L);

        /* 地址族 */
        lua_pushstring(L, rp->ai_family == AF_INET ? "ipv4" : "ipv6");
        lua_setfield(L, -2, "family");

        /* 获取 IP 地址字符串 */
        char addr_str[INET6_ADDRSTRLEN];
        if (rp->ai_family == AF_INET) {
            struct sockaddr_in *sin = (struct sockaddr_in *)rp->ai_addr;
            inet_ntop(AF_INET, &sin->sin_addr, addr_str, sizeof(addr_str));
        } else {
            struct sockaddr_in6 *sin6 = (struct sockaddr_in6 *)rp->ai_addr;
            inet_ntop(AF_INET6, &sin6->sin6_addr, addr_str, sizeof(addr_str));
        }
        lua_pushstring(L, addr_str);
        lua_setfield(L, -2, "address");

        /* 端口 */
        if (port > 0) {
            lua_pushinteger(L, port);
        } else if (rp->ai_family == AF_INET) {
            struct sockaddr_in *sin = (struct sockaddr_in *)rp->ai_addr;
            lua_pushinteger(L, ntohs(sin->sin_port));
        } else {
            struct sockaddr_in6 *sin6 = (struct sockaddr_in6 *)rp->ai_addr;
            lua_pushinteger(L, ntohs(sin6->sin6_port));
        }
        lua_setfield(L, -2, "port");

        /* 协议族名称 */
        lua_pushstring(L, rp->ai_family == AF_INET ? "AF_INET" : "AF_INET6");
        lua_setfield(L, -2, "family_name");

        /* 协议类型 */
        const char *socktype;
        switch (rp->ai_socktype) {
            case SOCK_STREAM: socktype = "STREAM"; break;
            case SOCK_DGRAM: socktype = "DGRAM"; break;
            default: socktype = "UNKNOWN"; break;
        }
        lua_pushstring(L, socktype);
        lua_setfield(L, -2, "socktype");

        lua_rawseti(L, -2, idx++);
    }

    freeaddrinfo(res);
    return 1;
}

static int lxiyuan_dns_resolve_one(lua_State *L) {
    const char *hostname = luaL_checkstring(L, 1);
    int port = 0;
    int family = AF_UNSPEC;

    if (lua_gettop(L) >= 2 && lua_isnumber(L, 2)) {
        port = (int)lua_tonumber(L, 2);
    }

    struct addrinfo hints, *res, *rp;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = family;
    hints.ai_socktype = SOCK_STREAM;

    char service[16];
    if (port > 0) {
        snprintf(service, sizeof(service), "%d", port);
    }

    int err = getaddrinfo(hostname, port > 0 ? service : NULL, &hints, &res);
    if (err != 0) {
        lua_pushnil(L);
        lua_pushstring(L, gai_strerror(err));
        return 2;
    }

    /* 只返回第一个结果 */
    for (rp = res; rp != NULL; rp = rp->ai_next) {
        char addr_str[INET6_ADDRSTRLEN];

        if (rp->ai_family == AF_INET) {
            struct sockaddr_in *sin = (struct sockaddr_in *)rp->ai_addr;
            inet_ntop(AF_INET, &sin->sin_addr, addr_str, sizeof(addr_str));
        } else {
            struct sockaddr_in6 *sin6 = (struct sockaddr_in6 *)rp->ai_addr;
            inet_ntop(AF_INET6, &sin6->sin6_addr, addr_str, sizeof(addr_str));
        }

        freeaddrinfo(res);

        lua_pushstring(L, addr_str);
        return 1;
    }

    freeaddrinfo(res);
    lua_pushnil(L);
    lua_pushstring(L, "no address found");
    return 2;
}

static int lxiyuan_dns_reverse(lua_State *L) {
    const char *ip = luaL_checkstring(L, 1);

    struct sockaddr_in sin;
    struct sockaddr_in6 sin6;
    int family;

    /* 检测 IP 地址类型 */
    if (strchr(ip, ':') != NULL) {
        /* IPv6 */
        memset(&sin6, 0, sizeof(sin6));
        sin6.sin6_family = AF_INET6;
        if (inet_pton(AF_INET6, ip, &sin6.sin6_addr) != 1) {
            lua_pushnil(L);
            lua_pushstring(L, "invalid IPv6 address");
            return 2;
        }
        family = AF_INET6;
    } else {
        /* IPv4 */
        memset(&sin, 0, sizeof(sin));
        sin.sin_family = AF_INET;
        if (inet_pton(AF_INET, ip, &sin.sin_addr) != 1) {
            lua_pushnil(L);
            lua_pushstring(L, "invalid IPv4 address");
            return 2;
        }
        family = AF_INET;
    }

    char hostname[NI_MAXHOST];
    int err;

    if (family == AF_INET) {
        err = getnameinfo((struct sockaddr *)&sin, sizeof(sin),
                         hostname, sizeof(hostname), NULL, 0, 0);
    } else {
        err = getnameinfo((struct sockaddr *)&sin6, sizeof(sin6),
                         hostname, sizeof(hostname), NULL, 0, 0);
    }

    if (err != 0) {
        lua_pushnil(L);
        lua_pushstring(L, gai_strerror(err));
        return 2;
    }

    lua_pushstring(L, hostname);
    return 1;
}

/* ==================== DNS 工具函数 ==================== */

static int lxiyuan_dns_is_ip(lua_State *L) {
    const char *str = luaL_checkstring(L, 1);

    struct in_addr addr4;
    struct in6_addr addr6;

    if (inet_pton(AF_INET, str, &addr4) == 1) {
        lua_pushstring(L, "ipv4");
        return 1;
    } else if (inet_pton(AF_INET6, str, &addr6) == 1) {
        lua_pushstring(L, "ipv6");
        return 1;
    } else {
        lua_pushnil(L);
        return 1;
    }
}

static int lxiyuan_dns_parse_url(lua_State *L) {
    const char *url = luaL_checkstring(L, 1);

    /* 简单的 URL 解析 */
    lua_newtable(L);

    const char *p = url;
    const char *scheme_end = strstr(p, "://");
    if (scheme_end) {
        lua_pushlstring(L, p, scheme_end - p);
        lua_setfield(L, -2, "scheme");
        p = scheme_end + 3;
    }

    /* 提取主机和端口 */
    const char *path_start = strchr(p, '/');
    const char *port_start = strchr(p, ':');
    const char *at_sign = strchr(p, '@');

    /* 检查认证信息 */
    if (at_sign && (!path_start || at_sign < path_start)) {
        const char *colon = strchr(p, ':');
        if (colon && colon < at_sign) {
            lua_pushlstring(L, p, colon - p);
            lua_setfield(L, -2, "user");
            lua_pushlstring(L, colon + 1, at_sign - colon - 1);
            lua_setfield(L, -2, "password");
        } else {
            lua_pushlstring(L, p, at_sign - p);
            lua_setfield(L, -2, "user");
        }
        p = at_sign + 1;
    }

    /* 主机名 */
    const char *host_end;
    if (port_start && (!path_start || port_start < path_start)) {
        host_end = port_start;
    } else if (path_start) {
        host_end = path_start;
    } else {
        host_end = p + strlen(p);
    }

    if (host_end > p) {
        lua_pushlstring(L, p, host_end - p);
        lua_setfield(L, -2, "host");
    }

    /* 端口 */
    if (port_start && (!path_start || port_start < path_start)) {
        const char *port_end = path_start ? path_start : p + strlen(p);
        char port_str[8];
        int port_len = port_end - port_start - 1;
        if (port_len > 0 && port_len < 8) {
            strncpy(port_str, port_start + 1, port_len);
            port_str[port_len] = '\0';
            lua_pushinteger(L, atoi(port_str));
            lua_setfield(L, -2, "port");
        }
    }

    /* 路径 */
    if (path_start) {
        lua_pushstring(L, path_start);
        lua_setfield(L, -2, "path");
    } else {
        lua_pushstring(L, "/");
        lua_setfield(L, -2, "path");
    }

    return 1;
}

/* ==================== DNS 缓存（简单实现）==================== */

static int lxiyuan_dns_getaddrinfo_sync(lua_State *L) {
    /* 同步获取地址信息，支持超时 */
    const char *hostname = luaL_checkstring(L, 1);
    const char *service = lua_gettop(L) >= 2 ? lua_tostring(L, 2) : NULL;
    int timeout_ms = 5000;

    if (lua_gettop(L) >= 3) {
        timeout_ms = (int)lua_tonumber(L, 3);
    }

    struct addrinfo hints, *res;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;

    /* 使用 poll 实现超时 */
    int pipe_fds[2];
    if (pipe(pipe_fds) != 0) {
        return luaL_error(L, "pipe failed");
    }

    pid_t pid = fork();
    if (pid < 0) {
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        return luaL_error(L, "fork failed");
    }

    if (pid == 0) {
        /* 子进程 */
        close(pipe_fds[0]);
        close(STDIN_FILENO);
        close(STDOUT_FILENO);
        close(STDERR_FILENO);

        int err = getaddrinfo(hostname, service, &hints, &res);
        if (err != 0) {
            exit(err);
        }

        /* 写入结果到管道 */
        write(pipe_fds[1], res, sizeof(struct addrinfo));
        close(pipe_fds[1]);
        freeaddrinfo(res);
        exit(0);
    }

    /* 父进程 */
    close(pipe_fds[1]);

    struct pollfd pfd;
    pfd.fd = pipe_fds[0];
    pfd.events = POLLIN;

    int poll_result = poll(&pfd, 1, timeout_ms);

    if (poll_result < 0) {
        close(pipe_fds[0]);
        kill(pid, SIGKILL);
        waitpid(pid, NULL, 0);
        return luaL_error(L, "poll failed");
    } else if (poll_result == 0) {
        /* 超时 */
        close(pipe_fds[0]);
        kill(pid, SIGKILL);
        waitpid(pid, NULL, 0);
        lua_pushnil(L);
        lua_pushstring(L, "timeout");
        return 2;
    }

    /* 读取子进程退出状态 */
    int status;
    waitpid(pid, &status, 0);
    close(pipe_fds[0]);

    if (WIFEXITED(status) && WEXITSTATUS(status) == 0) {
        /* 成功 */
        int err = getaddrinfo(hostname, service, &hints, &res);
        if (err != 0) {
            lua_pushnil(L);
            lua_pushstring(L, gai_strerror(err));
            return 2;
        }

        lua_newtable(L);
        int idx = 1;
        struct addrinfo *rp;

        for (rp = res; rp != NULL; rp = rp->ai_next) {
            char addr_str[INET6_ADDRSTRLEN];

            if (rp->ai_family == AF_INET) {
                struct sockaddr_in *sin = (struct sockaddr_in *)rp->ai_addr;
                inet_ntop(AF_INET, &sin->sin_addr, addr_str, sizeof(addr_str));
            } else {
                struct sockaddr_in6 *sin6 = (struct sockaddr_in6 *)rp->ai_addr;
                inet_ntop(AF_INET6, &sin6->sin6_addr, addr_str, sizeof(addr_str));
            }

            lua_pushstring(L, addr_str);
            lua_rawseti(L, -2, idx++);
        }

        freeaddrinfo(res);
        return 1;
    } else {
        lua_pushnil(L);
        lua_pushfstring(L, "resolve failed: %d", WEXITSTATUS(status));
        return 2;
    }
}

/* ==================== 模块注册 ==================== */

static const luaL_Reg dns_funcs[] = {
    {"resolve", lxiyuan_dns_resolve},
    {"resolve_one", lxiyuan_dns_resolve_one},
    {"reverse", lxiyuan_dns_reverse},
    {"is_ip", lxiyuan_dns_is_ip},
    {"parse_url", lxiyuan_dns_parse_url},
    {"getaddrinfo", lxiyuan_dns_getaddrinfo_sync},
    {NULL, NULL}
};

int luaopen_xiyuan_dns(lua_State *L) {
    luaL_newlib(L, dns_funcs);

    /* 版本信息 */
    lua_pushstring(L, "1.0.0");
    lua_setfield(L, -2, "_VERSION");

    return 1;
}
