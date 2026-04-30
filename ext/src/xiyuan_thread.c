/*
 * xiyuan_thread.c - 汐源邮箱多线程扩展
 *
 * 提供跨平台的多线程和并发原语支持
 */

#include "xiyuan.h"
#include <pthread.h>
#include <semaphore.h>
#include <errno.h>
#include <string.h>

/* ==================== 类型定义 ==================== */

typedef struct xiyuan_thread {
    pthread_t handle;
    int detached;
    void *(*start_routine)(void *);
    void *arg;
    int running;
} xiyuan_thread;

typedef struct xiyuan_mutex {
    pthread_mutex_t handle;
    int type;  /* PTHREAD_MUTEX_NORMAL/RECURSIVE */
} xiyuan_mutex;

typedef struct xiyuan_cond {
    pthread_cond_t handle;
} xiyuan_cond;

typedef struct xiyuan_sem {
    sem_t handle;
} xiyuan_sem;

typedef struct xiyuan_rwlock {
    pthread_rwlock_t handle;
} xiyuan_rwlock;

/* ==================== 线程操作 ==================== */

static int lxiyuan_thread_new(lua_State *L) {
    size_t nargs = lua_gettop(L);

    if (nargs < 1 || !lua_isfunction(L, 1)) {
        return luaL_error(L, "expected function as first argument");
    }

    xiyuan_thread *t = (xiyuan_thread *)lua_newuserdata(L, sizeof(xiyuan_thread));
    if (!t) {
        return luaL_error(L, "failed to allocate thread");
    }

    memset(t, 0, sizeof(xiyuan_thread));

    /* 复制函数到栈顶作为参数 */
    lua_pushvalue(L, 1);

    int err = pthread_create(&t->handle, NULL, NULL, NULL);
    if (err != 0) {
        lua_pop(L, 1);  /* 移除 userdata */
        return luaL_error(L, "pthread_create failed: %s", strerror(err));
    }

    t->running = 1;

    luaL_setmetatable(L, "xiyuan_thread");
    return 1;
}

static int lxiyuan_thread_join(lua_State *L) {
    xiyuan_thread *t = (xiyuan_thread *)luaL_checkudata(L, 1, "xiyuan_thread");

    if (!t->running) {
        lua_pushboolean(L, 0);
        return 1;
    }

    void *retval = NULL;
    int err = pthread_join(t->handle, &retval);
    if (err != 0) {
        return luaL_error(L, "pthread_join failed: %s", strerror(err));
    }

    t->running = 0;

    if (retval) {
        lua_pushlightuserdata(L, retval);
    } else {
        lua_pushnil(L);
    }
    return 1;
}

static int lxiyuan_thread_detach(lua_State *L) {
    xiyuan_thread *t = (xiyuan_thread *)luaL_checkudata(L, 1, "xiyuan_thread");

    if (!t->detached && t->running) {
        int err = pthread_detach(t->handle);
        if (err != 0) {
            return luaL_error(L, "pthread_detach failed: %s", strerror(err));
        }
        t->detached = 1;
    }

    return 0;
}

static int lxiyuan_thread_gc(lua_State *L) {
    xiyuan_thread *t = (xiyuan_thread *)luaL_checkudata(L, 1, "xiyuan_thread");

    if (t->running && !t->detached) {
        pthread_detach(t->handle);
    }

    return 0;
}

/* ==================== 互斥锁操作 ==================== */

static int lxiyuan_mutex_new(lua_State *L) {
    xiyuan_mutex *m = (xiyuan_mutex *)lua_newuserdata(L, sizeof(xiyuan_mutex));
    if (!m) {
        return luaL_error(L, "failed to allocate mutex");
    }

    pthread_mutexattr_t attr;
    pthread_mutexattr_init(&attr);

    /* 检查是否创建递归锁 */
    int recursive = lua_gettop(L) >= 1 && lua_isboolean(L, 1) && lua_toboolean(L, 1);
    if (recursive) {
        pthread_mutexattr_settype(&attr, PTHREAD_MUTEX_RECURSIVE);
        m->type = PTHREAD_MUTEX_RECURSIVE;
    } else {
        m->type = PTHREAD_MUTEX_NORMAL;
    }

    int err = pthread_mutex_init(&m->handle, &attr);
    pthread_mutexattr_destroy(&attr);

    if (err != 0) {
        lua_pop(L, 1);
        return luaL_error(L, "pthread_mutex_init failed: %s", strerror(err));
    }

    luaL_setmetatable(L, "xiyuan_mutex");
    return 1;
}

static int lxiyuan_mutex_lock(lua_State *L) {
    xiyuan_mutex *m = (xiyuan_mutex *)luaL_checkudata(L, 1, "xiyuan_mutex");

    int err = pthread_mutex_lock(&m->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_mutex_lock failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_mutex_trylock(lua_State *L) {
    xiyuan_mutex *m = (xiyuan_mutex *)luaL_checkudata(L, 1, "xiyuan_mutex");

    int err = pthread_mutex_trylock(&m->handle);
    if (err == EBUSY) {
        lua_pushboolean(L, 0);
    } else if (err != 0) {
        return luaL_error(L, "pthread_mutex_trylock failed: %s", strerror(err));
    } else {
        lua_pushboolean(L, 1);
    }
    return 1;
}

static int lxiyuan_mutex_unlock(lua_State *L) {
    xiyuan_mutex *m = (xiyuan_mutex *)luaL_checkudata(L, 1, "xiyuan_mutex");

    int err = pthread_mutex_unlock(&m->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_mutex_unlock failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_mutex_gc(lua_State *L) {
    xiyuan_mutex *m = (xiyuan_mutex *)luaL_checkudata(L, 1, "xiyuan_mutex");
    pthread_mutex_destroy(&m->handle);
    return 0;
}

/* ==================== 条件变量操作 ==================== */

static int lxiyuan_cond_new(lua_State *L) {
    xiyuan_cond *c = (xiyuan_cond *)lua_newuserdata(L, sizeof(xiyuan_cond));
    if (!c) {
        return luaL_error(L, "failed to allocate condition");
    }

    int err = pthread_cond_init(&c->handle, NULL);
    if (err != 0) {
        lua_pop(L, 1);
        return luaL_error(L, "pthread_cond_init failed: %s", strerror(err));
    }

    luaL_setmetatable(L, "xiyuan_cond");
    return 1;
}

static int lxiyuan_cond_wait(lua_State *L) {
    xiyuan_cond *c = (xiyuan_cond *)luaL_checkudata(L, 1, "xiyuan_cond");
    xiyuan_mutex *m = (xiyuan_mutex *)luaL_checkudata(L, 2, "xiyuan_mutex");

    int err = pthread_cond_wait(&c->handle, &m->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_cond_wait failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_cond_signal(lua_State *L) {
    xiyuan_cond *c = (xiyuan_cond *)luaL_checkudata(L, 1, "xiyuan_cond");

    int err = pthread_cond_signal(&c->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_cond_signal failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_cond_broadcast(lua_State *L) {
    xiyuan_cond *c = (xiyuan_cond *)luaL_checkudata(L, 1, "xiyuan_cond");

    int err = pthread_cond_broadcast(&c->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_cond_broadcast failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_cond_gc(lua_State *L) {
    xiyuan_cond *c = (xiyuan_cond *)luaL_checkudata(L, 1, "xiyuan_cond");
    pthread_cond_destroy(&c->handle);
    return 0;
}

/* ==================== 信号量操作 ==================== */

static int lxiyuan_sem_new(lua_State *L) {
    unsigned int value = 0;
    if (lua_gettop(L) >= 1 && lua_isnumber(L, 1)) {
        value = (unsigned int)lua_tonumber(L, 1);
    }

    xiyuan_sem *s = (xiyuan_sem *)lua_newuserdata(L, sizeof(xiyuan_sem));
    if (!s) {
        return luaL_error(L, "failed to allocate semaphore");
    }

    int err = sem_init(&s->handle, 0, value);
    if (err != 0) {
        lua_pop(L, 1);
        return luaL_error(L, "sem_init failed: %s", strerror(err));
    }

    luaL_setmetatable(L, "xiyuan_sem");
    return 1;
}

static int lxiyuan_sem_wait(lua_State *L) {
    xiyuan_sem *s = (xiyuan_sem *)luaL_checkudata(L, 1, "xiyuan_sem");

    int err = sem_wait(&s->handle);
    if (err != 0) {
        return luaL_error(L, "sem_wait failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_sem_trywait(lua_State *L) {
    xiyuan_sem *s = (xiyuan_sem *)luaL_checkudata(L, 1, "xiyuan_sem");

    int err = sem_trywait(&s->handle);
    if (err == EAGAIN) {
        lua_pushboolean(L, 0);
    } else if (err != 0) {
        return luaL_error(L, "sem_trywait failed: %s", strerror(err));
    } else {
        lua_pushboolean(L, 1);
    }
    return 1;
}

static int lxiyuan_sem_post(lua_State *L) {
    xiyuan_sem *s = (xiyuan_sem *)luaL_checkudata(L, 1, "xiyuan_sem");

    int err = sem_post(&s->handle);
    if (err != 0) {
        return luaL_error(L, "sem_post failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_sem_gc(lua_State *L) {
    xiyuan_sem *s = (xiyuan_sem *)luaL_checkudata(L, 1, "xiyuan_sem");
    sem_destroy(&s->handle);
    return 0;
}

/* ==================== 读写锁操作 ==================== */

static int lxiyuan_rwlock_new(lua_State *L) {
    xiyuan_rwlock *r = (xiyuan_rwlock *)lua_newuserdata(L, sizeof(xiyuan_rwlock));
    if (!r) {
        return luaL_error(L, "failed to allocate rwlock");
    }

    int err = pthread_rwlock_init(&r->handle, NULL);
    if (err != 0) {
        lua_pop(L, 1);
        return luaL_error(L, "pthread_rwlock_init failed: %s", strerror(err));
    }

    luaL_setmetatable(L, "xiyuan_rwlock");
    return 1;
}

static int lxiyuan_rwlock_rdlock(lua_State *L) {
    xiyuan_rwlock *r = (xiyuan_rwlock *)luaL_checkudata(L, 1, "xiyuan_rwlock");

    int err = pthread_rwlock_rdlock(&r->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_rwlock_rdlock failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_rwlock_wrlock(lua_State *L) {
    xiyuan_rwlock *r = (xiyuan_rwlock *)luaL_checkudata(L, 1, "xiyuan_rwlock");

    int err = pthread_rwlock_wrlock(&r->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_rwlock_wrlock failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_rwlock_unlock(lua_State *L) {
    xiyuan_rwlock *r = (xiyuan_rwlock *)luaL_checkudata(L, 1, "xiyuan_rwlock");

    int err = pthread_rwlock_unlock(&r->handle);
    if (err != 0) {
        return luaL_error(L, "pthread_rwlock_unlock failed: %s", strerror(err));
    }

    return 0;
}

static int lxiyuan_rwlock_gc(lua_State *L) {
    xiyuan_rwlock *r = (xiyuan_rwlock *)luaL_checkudata(L, 1, "xiyuan_rwlock");
    pthread_rwlock_destroy(&r->handle);
    return 0;
}

/* ==================== 其他工具函数 ==================== */

static int lxiyuan_thread_self(lua_State *L) {
    lua_pushinteger(L, (lua_Integer)pthread_self());
    return 1;
}

static int lxiyuan_yield(lua_State *L) {
    pthread_yield_np();
    return 0;
}

static int lxiyuan_sleep(lua_State *L) {
    double seconds = luaL_checknumber(L, 1);

    struct timespec ts;
    ts.tv_sec = (time_t)seconds;
    ts.tv_nsec = (long)((seconds - ts.tv_sec) * 1000000000L);

    nanosleep(&ts, NULL);
    return 0;
}

/* ==================== 模块注册 ==================== */

static const luaL_Reg thread_funcs[] = {
    {"thread", lxiyuan_thread_new},
    {"mutex", lxiyuan_mutex_new},
    {"cond", lxiyuan_cond_new},
    {"sem", lxiyuan_sem_new},
    {"rwlock", lxiyuan_rwlock_new},
    {"self", lxiyuan_thread_self},
    {"yield", lxiyuan_yield},
    {"sleep", lxiyuan_sleep},
    {NULL, NULL}
};

static const luaL_Reg thread_methods[] = {
    {"join", lxiyuan_thread_join},
    {"detach", lxiyuan_thread_detach},
    {"__gc", lxiyuan_thread_gc},
    {NULL, NULL}
};

static const luaL_Reg mutex_methods[] = {
    {"lock", lxiyuan_mutex_lock},
    {"trylock", lxiyuan_mutex_trylock},
    {"unlock", lxiyuan_mutex_unlock},
    {"__gc", lxiyuan_mutex_gc},
    {NULL, NULL}
};

static const luaL_Reg cond_methods[] = {
    {"wait", lxiyuan_cond_wait},
    {"signal", lxiyuan_cond_signal},
    {"broadcast", lxiyuan_cond_broadcast},
    {"__gc", lxiyuan_cond_gc},
    {NULL, NULL}
};

static const luaL_Reg sem_methods[] = {
    {"wait", lxiyuan_sem_wait},
    {"trywait", lxiyuan_sem_trywait},
    {"post", lxiyuan_sem_post},
    {"__gc", lxiyuan_sem_gc},
    {NULL, NULL}
};

static const luaL_Reg rwlock_methods[] = {
    {"rdlock", lxiyuan_rwlock_rdlock},
    {"wrlock", lxiyuan_rwlock_wrlock},
    {"unlock", lxiyuan_rwlock_unlock},
    {"__gc", lxiyuan_rwlock_gc},
    {NULL, NULL}
};

int luaopen_xiyuan_thread(lua_State *L) {
    /* 注册模块函数 */
    luaL_newlib(L, thread_funcs);

    /* 创建元表 */
    luaL_newmetatable(L, "xiyuan_thread");
    luaL_setfuncs(L, thread_methods, 0);
    lua_pop(L, 1);

    luaL_newmetatable(L, "xiyuan_mutex");
    luaL_setfuncs(L, mutex_methods, 0);
    lua_pop(L, 1);

    luaL_newmetatable(L, "xiyuan_cond");
    luaL_setfuncs(L, cond_methods, 0);
    lua_pop(L, 1);

    luaL_newmetatable(L, "xiyuan_sem");
    luaL_setfuncs(L, sem_methods, 0);
    lua_pop(L, 1);

    luaL_newmetatable(L, "xiyuan_rwlock");
    luaL_setfuncs(L, rwlock_methods, 0);
    lua_pop(L, 1);

    return 1;
}
