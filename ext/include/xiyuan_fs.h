/**
 * @file xiyyuan_fs.h
 * @brief XiYuan Mailbox Filesystem Extension Header
 */

#ifndef XIYUAN_FS_H
#define XIYUAN_FS_H

#include <sys/types.h>
#include <sys/stat.h>
#include "xiyuan.h"

/* 文件类型 */
typedef enum {
    XIYUAN_FS_UNKNOWN = 0,
    XIYUAN_FS_REGULAR = 1,     /* 普通文件 */
    XIYUAN_FS_DIRECTORY = 2,   /* 目录 */
    XIYUAN_FS_SYMLINK = 3,     /* 符号链接 */
    XIYUAN_FS_BLOCK = 4,        /* 块设备 */
    XIYUAN_FS_CHAR = 5,         /* 字符设备 */
    XIYUAN_FS_PIPE = 6,         /* 管道 */
    XIYUAN_FS_SOCKET = 7,      /* 套接字 */
} xiyuan_fs_type_t;

/* 文件信息 */
typedef struct xiyuan_fs_stat_s {
    xiyuan_fs_type_t type;     /* 文件类型 */
    off_t size;                /* 文件大小 */
    blkcnt_t blocks;           /* 占用的块数 */
    uid_t uid;                 /* 用户ID */
    gid_t gid;                 /* 组ID */
    mode_t mode;               /* 权限模式 */
    time_t atime;              /* 访问时间 */
    time_t mtime;              /* 修改时间 */
    time_t ctime;              /* 状态改变时间 */
    dev_t dev;                 /* 设备号 */
    ino_t ino;                 /* inode号 */
    nlink_t nlink;             /* 硬链接数 */
} xiyuan_fs_stat_t;

/* 文件打开模式 */
typedef enum {
    XIYUAN_FS_RDONLY = 0,       /* 只读 */
    XIYUAN_FS_WRONLY = 1,       /* 只写 */
    XIYUAN_FS_RDWR = 2,         /* 读写 */
    XIYUAN_FS_APPEND = 4,       /* 追加 */
    XIYUAN_FS_CREATE = 8,       /* 创建 */
    XIYUAN_FS_TRUNC = 16,      /* 截断 */
    XIYUAN_FS_EXCL = 32,       /* 排他 */
    XIYUAN_FS_NONBLOCK = 64,   /* 非阻塞 */
    XIYUAN_FS_SYNC = 128,      /* 同步 */
} xiyuan_fs_mode_t;

/* 汐源文件对象 */
typedef struct xiyuan_fs_file_s {
    int fd;                     /* 文件描述符 */
    char *path;                /* 文件路径 */
    bool eof;                  /* 是否已到文件末尾 */
    bool error;                /* 是否有错误 */
} xiyuan_fs_file_t;

/* 目录对象 */
typedef struct xiyuan_fs_dir_s {
    void *dir;                  /* 平台相关目录句柄 */
    char *path;                /* 目录路径 */
    char *entry_name;          /* 当前条目名称 */
    xiyuan_fs_stat_t entry_stat; /* 当前条目状态 */
} xiyuan_fs_dir_t;

/* 文件权限 */
typedef enum {
    XIYUAN_FS_PERM_RUSR = 0400,
    XIYUAN_FS_PERM_WUSR = 0200,
    XIYUAN_FS_PERM_XUSR = 0100,
    XIYUAN_FS_PERM_RGRP = 0040,
    XIYUAN_FS_PERM_WGRP = 0020,
    XIYUAN_FS_PERM_XGRP = 0010,
    XIYUAN_FS_PERM_ROTH = 0004,
    XIYUAN_FS_PERM_WOTH = 0002,
    XIYUAN_FS_PERM_XOTH = 0001,
} xiyuan_fs_perm_t;

/* API 声明 */

/* 路径操作 */
XIYUAN_API char* xiyuan_fs_realpath(const char *path);
XIYUAN_API char* xiyuan_fs_dirname(const char *path);
XIYUAN_API char* xiyuan_fs_basename(const char *path);
XIYUAN_API char* xiyuan_fs_join(const char *path1, const char *path2);
XIYUAN_API char* xiyuan_fs_join_ex(size_t count, ...);
XIYUAN_API char* xiyuan_fs_normalize(const char *path);
XIYUAN_API bool xiyuan_fs_is_absolute(const char *path);
XIYUAN_API char* xiyuan_fs_expand(const char *path);

/* 文件状态 */
XIYUAN_API int xiyuan_fs_stat(const char *path, xiyuan_fs_stat_t *st);
XIYUAN_API int xiyuan_fs_lstat(const char *path, xiyuan_fs_stat_t *st);
XIYUAN_API int xiyuan_fs_fstat(int fd, xiyuan_fs_stat_t *st);
XIYUAN_API bool xiyuan_fs_exists(const char *path);
XIYUAN_API bool xiyuan_fs_is_file(const char *path);
XIYUAN_API bool xiyuan_fs_is_dir(const char *path);
XIYUAN_API bool xiyuan_fs_is_link(const char *path);

/* 文件操作 */
XIYUAN_API int xiyuan_fs_mkdir(const char *path, mode_t mode);
XIYUAN_API int xiyuan_fs_mkdir_p(const char *path, mode_t mode);
XIYUAN_API int xiyuan_fs_rmdir(const char *path);
XIYUAN_API int xiyuan_fs_remove(const char *path);
XIYUAN_API int xiyuan_fs_rename(const char *old_path, const char *new_path);
XIYUAN_API int xiyuan_fs_copy(const char *src, const char *dst);
XIYUAN_API int xiyuan_fs_link(const char *old_path, const char *new_path);
XIYUAN_API int xiyuan_fs_symlink(const char *target, const char *link_path);
XIYUAN_API char* xiyuan_fs_readlink(const char *path);
XIYUAN_API int xiyuan_fs_chmod(const char *path, mode_t mode);
XIYUAN_API int xiyuan_fs_chown(const char *path, uid_t uid, gid_t gid);

/* 文件读写 */
XIYUAN_API xiyuan_fs_file_t* xiyuan_fs_open(const char *path, int flags);
XIYUAN_API void xiyuan_fs_close(xiyuan_fs_file_t *file);
XIYUAN_API ssize_t xiyuan_fs_read(xiyuan_fs_file_t *file, void *buf, size_t count);
XIYUAN_API ssize_t xiyuan_fs_write(xiyuan_fs_file_t *file, const void *buf, size_t count);
XIYUAN_API ssize_t xiyuan_fs_pread(xiyuan_fs_file_t *file, void *buf, size_t count, off_t offset);
XIYUAN_API ssize_t xiyuan_fs_pwrite(xiyuan_fs_file_t *file, const void *buf, size_t count, off_t offset);
XIYUAN_API off_t xiyuan_fs_seek(xiyuan_fs_file_t *file, off_t offset, int whence);
XIYUAN_API off_t xiyuan_fs_tell(xiyuan_fs_file_t *file);
XIYUAN_API int xiyuan_fs_sync(xiyuan_fs_file_t *file);
XIYUAN_API int xiyuan_fs_truncate(const char *path, off_t length);
XIYUAN_API int xiyuan_fs_ftruncate(xiyuan_fs_file_t *file, off_t length);

/* 快捷函数 */
XIYUAN_API char* xiyuan_fs_read_text(const char *path);
XIYUAN_API int xiyuan_fs_write_text(const char *path, const char *content);
XIYUAN_API char* xiyuan_fs_read_binary(const char *path, size_t *size);
XIYUAN_API int xiyuan_fs_write_binary(const char *path, const char *data, size_t size);

/* 目录操作 */
XIYUAN_API xiyuan_fs_dir_t* xiyuan_fs_dir_open(const char *path);
XIYUAN_API void xiyuan_fs_dir_close(xiyuan_fs_dir_t *dir);
XIYUAN_API const char* xiyuan_fs_dir_read(xiyuan_fs_dir_t *dir);
XIYUAN_API void xiyuan_fs_dir_rewind(xiyuan_fs_dir_t *dir);
XIYUAN_API char** xiyuan_fs_list(const char *path, const char *pattern, int flags);
XIYUAN_API int xiyuan_fs_walk(const char *path, int (*callback)(const char *path, xiyuan_fs_stat_t *st, void *data), void *data);

/* 临时文件 */
XIYUAN_API char* xiyuan_fs_tempnam(const char *dir, const char *prefix);
XIYUAN_API xiyuan_fs_file_t* xiyuan_fs_tempfile(const char *dir);

/* 工具 */
XIYUAN_API const char* xiyuan_fs_getcwd(void);
XIYUAN_API int xiyuan_fs_chdir(const char *path);
XIYUAN_API int xiyuan_fs_mkdtemp(char *template);
XIYUAN_API int xiyuan_fs_access(const char *path, int mode);
XIYUAN_API char* xiyuan_fs_getenv(const char *name);
XIYUAN_API int xiyuan_fs_setenv(const char *name, const char *value, int overwrite);

/* Lua 绑定 */
XIYUAN_API int luaopen_xiyuan_fs(lua_State *L);

#endif /* XIYUAN_FS_H */
