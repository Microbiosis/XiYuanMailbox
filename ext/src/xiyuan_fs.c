/**
 * @file xiyuan_fs.c
 * @brief 汐源邮箱文件系统扩展实现
 */

#include "xiyuan_fs.h"
#include <dirent.h>
#include <libgen.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <fnmatch.h>

/* ==================== 路径操作 ==================== */

/**
 * @brief 获取真实路径
 */
char* xiyuan_fs_realpath(const char *path) {
    return realpath(path, NULL);
}

/**
 * @brief 获取目录名
 */
char* xiyuan_fs_dirname(const char *path) {
    if (!path) return NULL;
    char *p = xiyuan_strdup(path);
    return dirname(p);
}

/**
 * @brief 获取文件名
 */
char* xiyuan_fs_basename(const char *path) {
    if (!path) return NULL;
    char *p = xiyuan_strdup(path);
    return basename(p);
}

/**
 * @brief 连接路径
 */
char* xiyuan_fs_join(const char *path1, const char *path2) {
    size_t len1 = path1 ? xiyuan_strlen(path1) : 0;
    size_t len2 = path2 ? xiyuan_strlen(path2) : 0;
    char *result;
    size_t pos = 0;

    /* 计算长度 */
    size_t total = len1 + len2 + 2;
    if (len1 > 0 && path1[len1 - 1] == '/') total--;
    if (len2 > 0 && path2[0] == '/') total--;

    result = (char*)xiyuan_malloc(total + 1);

    if (len1 > 0) {
        xiyuan_strcpy(result, path1);
        pos = len1;
        if (pos > 0 && result[pos - 1] != '/') {
            result[pos++] = '/';
        }
    }

    if (len2 > 0) {
        if (len2 > 0 && path2[0] == '/') {
            xiyuan_strcpy(result + pos, path2 + 1);
        } else {
            xiyuan_strcpy(result + pos, path2);
        }
    } else {
        result[pos] = '\0';
    }

    return result;
}

/**
 * @brief 多个路径连接
 */
char* xiyuan_fs_join_ex(size_t count, ...) {
    va_list ap;
    size_t total_len = 1;
    char **parts;
    char *result;
    char *dst;
    size_t i;

    if (count == 0) return xiyuan_strdup("");

    parts = (char**)xiyuan_malloc(count * sizeof(char*));
    if (!parts) return NULL;

    va_start(ap, count);
    for (i = 0; i < count; i++) {
        parts[i] = va_arg(ap, char*);
        total_len += xiyuan_strlen(parts[i]) + 1;
    }
    va_end(ap);

    result = (char*)xiyuan_malloc(total_len);
    if (!result) {
        xiyuan_free(parts);
        return NULL;
    }

    dst = result;
    for (i = 0; i < count; i++) {
        size_t len = xiyuan_strlen(parts[i]);
        if (len > 0) {
            if (dst > result && dst[-1] != '/' && parts[i][0] != '/') {
                *dst++ = '/';
            }
            xiyuan_strcpy(dst, parts[i]);
            dst += len;
        }
    }
    *dst = '\0';

    xiyuan_free(parts);
    return result;
}

/**
 * @brief 规范化路径
 */
char* xiyuan_fs_normalize(const char *path) {
    char *resolved = xiyuan_fs_realpath(path);
    return resolved ? resolved : xiyuan_strdup(path);
}

/**
 * @brief 检查是否为绝对路径
 */
bool xiyuan_fs_is_absolute(const char *path) {
    if (!path) return false;
#ifdef XIYUAN_PLATFORM_WINDOWS
    /* Windows: X:\ 或 \\ */
    if (path[0] == '/' && path[1] == '/') return true;
    if (isalpha(path[0]) && path[1] == ':') return true;
    return false;
#else
    return path[0] == '/';
#endif
}

/**
 * @brief 展开路径中的 ~ 和环境变量
 */
char* xiyuan_fs_expand(const char *path) {
    if (!path) return NULL;

    char *result;
    const char *src = path;
    char *dst;
    size_t len;

    /* 计算展开后的长度 */
    len = xiyuan_strlen(path) * 2 + 256;
    result = (char*)xiyuan_malloc(len);
    if (!result) return NULL;

    dst = result;

    while (*src) {
        if (*src == '~' && (src == path || src[-1] == '/')) {
            char *home = getenv("HOME");
            if (home) {
                xiyuan_strcpy(dst, home);
                dst += xiyuan_strlen(home);
                src++;
            } else {
                *dst++ = *src++;
            }
        } else if (*src == '$') {
            /* 环境变量 */
            src++;
            char var_name[256];
            char *v_dst = var_name;
            while (*src && (isalnum(*src) || *src == '_')) {
                *v_dst++ = *src++;
            }
            *v_dst = '\0';
            char *var_val = getenv(var_name);
            if (var_val) {
                xiyuan_strcpy(dst, var_val);
                dst += xiyuan_strlen(var_val);
            }
        } else {
            *dst++ = *src++;
        }
    }
    *dst = '\0';

    return result;
}

/* ==================== 文件状态 ==================== */

/**
 * @brief 获取文件状态
 */
int xiyuan_fs_stat(const char *path, xiyuan_fs_stat_t *st) {
    struct stat buf;
    if (!path || !st) return -1;

    if (stat(path, &buf) != 0) return -1;

    st->size = buf.st_size;
    st->blocks = buf.st_blocks;
    st->uid = buf.st_uid;
    st->gid = buf.st_gid;
    st->mode = buf.st_mode;
    st->atime = buf.st_atime;
    st->mtime = buf.st_mtime;
    st->ctime = buf.st_ctime;
    st->dev = buf.st_dev;
    st->ino = buf.st_ino;
    st->nlink = buf.st_nlink;

    if (S_ISREG(buf.st_mode)) st->type = XIYUAN_FS_REGULAR;
    else if (S_ISDIR(buf.st_mode)) st->type = XIYUAN_FS_DIRECTORY;
    else if (S_ISLNK(buf.st_mode)) st->type = XIYUAN_FS_SYMLINK;
    else if (S_ISBLK(buf.st_mode)) st->type = XIYUAN_FS_BLOCK;
    else if (S_ISCHR(buf.st_mode)) st->type = XIYUAN_FS_CHAR;
    else if (S_ISFIFO(buf.st_mode)) st->type = XIYUAN_FS_PIPE;
    else if (S_ISSOCK(buf.st_mode)) st->type = XIYUAN_FS_SOCKET;
    else st->type = XIYUAN_FS_UNKNOWN;

    return 0;
}

/**
 * @brief 获取符号链接状态
 */
int xiyuan_fs_lstat(const char *path, xiyuan_fs_stat_t *st) {
    struct stat buf;
    if (!path || !st) return -1;

    if (lstat(path, &buf) != 0) return -1;

    return xiyuan_fs_stat(path, st);
}

/**
 * @brief 获取文件描述符状态
 */
int xiyuan_fs_fstat(int fd, xiyuan_fs_stat_t *st) {
    struct stat buf;
    if (!st || fd < 0) return -1;

    if (fstat(fd, &buf) != 0) return -1;

    st->size = buf.st_size;
    st->blocks = buf.st_blocks;
    st->uid = buf.st_uid;
    st->gid = buf.st_gid;
    st->mode = buf.st_mode;
    st->atime = buf.st_atime;
    st->mtime = buf.st_mtime;
    st->ctime = buf.st_ctime;
    st->dev = buf.st_dev;
    st->ino = buf.st_ino;
    st->nlink = buf.st_nlink;

    if (S_ISREG(buf.st_mode)) st->type = XIYUAN_FS_REGULAR;
    else if (S_ISDIR(buf.st_mode)) st->type = XIYUAN_FS_DIRECTORY;
    else st->type = XIYUAN_FS_UNKNOWN;

    return 0;
}

/**
 * @brief 检查文件是否存在
 */
bool xiyuan_fs_exists(const char *path) {
    return access(path, F_OK) == 0;
}

/**
 * @brief 检查是否为普通文件
 */
bool xiyuan_fs_is_file(const char *path) {
    xiyuan_fs_stat_t st;
    if (xiyuan_fs_stat(path, &st) != 0) return false;
    return st.type == XIYUAN_FS_REGULAR;
}

/**
 * @brief 检查是否为目录
 */
bool xiyuan_fs_is_dir(const char *path) {
    xiyuan_fs_stat_t st;
    if (xiyuan_fs_stat(path, &st) != 0) return false;
    return st.type == XIYUAN_FS_DIRECTORY;
}

/**
 * @brief 检查是否为符号链接
 */
bool xiyuan_fs_is_link(const char *path) {
    xiyuan_fs_stat_t st;
    if (xiyuan_fs_lstat(path, &st) != 0) return false;
    return st.type == XIYUAN_FS_SYMLINK;
}

/* ==================== 文件操作 ==================== */

/**
 * @brief 创建目录
 */
int xiyuan_fs_mkdir(const char *path, mode_t mode) {
    if (!path) return -1;
    return mkdir(path, mode);
}

/**
 * @brief 创建目录（递归）
 */
int xiyuan_fs_mkdir_p(const char *path, mode_t mode) {
    char *p;
    char *path_copy;
    int result = 0;

    if (!path) return -1;

    path_copy = xiyuan_strdup(path);
    if (!path_copy) return -1;

    /* 跳过开头的 / */
    p = path_copy;
#ifdef XIYUAN_PLATFORM_WINDOWS
    if (p[0] && p[1] == ':') p += 2;
#endif
    if (*p == '/') p++;

    while (*p && result == 0) {
        /* 找到下一个 / */
        while (*p && *p != '/') p++;
        if (*p == '/') {
            *p = '\0';
            if (path_copy[0]) {
                result = mkdir(path_copy, mode);
                if (result != 0 && errno != EEXIST) break;
                result = 0;
            }
            *p++ = '/';
        }
    }

    /* 创建最后一个目录 */
    if (result == 0 && *path_copy) {
        result = mkdir(path_copy, mode);
        if (result != 0 && errno != EEXIST) result = -1;
        else result = 0;
    }

    xiyuan_free(path_copy);
    return result;
}

/**
 * @brief 删除目录
 */
int xiyuan_fs_rmdir(const char *path) {
    return rmdir(path);
}

/**
 * @brief 删除文件
 */
int xiyuan_fs_remove(const char *path) {
    return remove(path);
}

/**
 * @brief 重命名文件
 */
int xiyuan_fs_rename(const char *old_path, const char *new_path) {
    return rename(old_path, new_path);
}

/**
 * @brief 复制文件
 */
int xiyuan_fs_copy(const char *src, const char *dst) {
    int src_fd, dst_fd;
    char buf[8192];
    ssize_t n;

    src_fd = open(src, O_RDONLY);
    if (src_fd < 0) return -1;

    dst_fd = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (dst_fd < 0) {
        close(src_fd);
        return -1;
    }

    while ((n = read(src_fd, buf, sizeof(buf))) > 0) {
        if (write(dst_fd, buf, n) != n) {
            close(src_fd);
            close(dst_fd);
            return -1;
        }
    }

    close(src_fd);
    close(dst_fd);

    return n < 0 ? -1 : 0;
}

/**
 * @brief 创建硬链接
 */
int xiyuan_fs_link(const char *old_path, const char *new_path) {
    return link(old_path, new_path);
}

/**
 * @brief 创建符号链接
 */
int xiyuan_fs_symlink(const char *target, const char *link_path) {
    return symlink(target, link_path);
}

/**
 * @brief 读取符号链接
 */
char* xiyuan_fs_readlink(const char *path) {
    char buf[1024];
    ssize_t n = readlink(path, buf, sizeof(buf) - 1);
    if (n < 0) return NULL;
    buf[n] = '\0';
    return xiyuan_strdup(buf);
}

/**
 * @brief 改变权限
 */
int xiyuan_fs_chmod(const char *path, mode_t mode) {
    return chmod(path, mode);
}

/**
 * @brief 改变所有者
 */
int xiyuan_fs_chown(const char *path, uid_t uid, gid_t gid) {
    return chown(path, uid, gid);
}

/* ==================== 文件读写 ==================== */

/**
 * @brief 打开文件
 */
xiyuan_fs_file_t* xiyuan_fs_open(const char *path, int flags) {
    int fd;
    int oflags = 0;

    if (!path) return NULL;

    /* 转换标志 */
    if (flags & XIYUAN_FS_RDWR) {
        oflags = O_RDWR;
    } else if (flags & XIYUAN_FS_WRONLY) {
        oflags = O_WRONLY;
    } else {
        oflags = O_RDONLY;
    }

    if (flags & XIYUAN_FS_APPEND) oflags |= O_APPEND;
    if (flags & XIYUAN_FS_CREATE) oflags |= O_CREAT;
    if (flags & XIYUAN_FS_TRUNC) oflags |= O_TRUNC;
    if (flags & XIYUAN_FS_EXCL) oflags |= O_EXCL;
    if (flags & XIYUAN_FS_NONBLOCK) oflags |= O_NONBLOCK;
#ifndef XIYUAN_PLATFORM_WINDOWS
    if (flags & XIYUAN_FS_SYNC) oflags |= O_SYNC;
#endif

    fd = open(path, oflags, 0644);
    if (fd < 0) return NULL;

    xiyuan_fs_file_t *file = (xiyuan_fs_file_t*)xiyuan_malloc(sizeof(xiyuan_fs_file_t));
    if (!file) {
        close(fd);
        return NULL;
    }

    file->fd = fd;
    file->path = xiyuan_strdup(path);
    file->eof = false;
    file->error = false;

    return file;
}

/**
 * @brief 关闭文件
 */
void xiyuan_fs_close(xiyuan_fs_file_t *file) {
    if (!file) return;
    if (file->fd >= 0) close(file->fd);
    if (file->path) xiyuan_free(file->path);
    xiyuan_free(file);
}

/**
 * @brief 读取文件
 */
ssize_t xiyuan_fs_read(xiyuan_fs_file_t *file, void *buf, size_t count) {
    ssize_t n = read(file->fd, buf, count);
    if (n == 0) file->eof = true;
    if (n < 0) file->error = true;
    return n;
}

/**
 * @brief 写入文件
 */
ssize_t xiyuan_fs_write(xiyuan_fs_file_t *file, const void *buf, size_t count) {
    ssize_t n = write(file->fd, buf, count);
    if (n < 0) file->error = true;
    return n;
}

/**
 * @brief 预读
 */
ssize_t xiyuan_fs_pread(xiyuan_fs_file_t *file, void *buf, size_t count, off_t offset) {
    return pread(file->fd, buf, count, offset);
}

/**
 * @brief 预写
 */
ssize_t xiyuan_fs_pwrite(xiyuan_fs_file_t *file, const void *buf, size_t count, off_t offset) {
    return pwrite(file->fd, buf, count, offset);
}

/**
 * @brief 定位
 */
off_t xiyuan_fs_seek(xiyuan_fs_file_t *file, off_t offset, int whence) {
    return lseek(file->fd, offset, whence);
}

/**
 * @brief 获取当前位置
 */
off_t xiyuan_fs_tell(xiyuan_fs_file_t *file) {
    return lseek(file->fd, 0, SEEK_CUR);
}

/**
 * @brief 同步
 */
int xiyuan_fs_sync(xiyuan_fs_file_t *file) {
#ifndef XIYUAN_PLATFORM_WINDOWS
    return fsync(file->fd);
#else
    return FlushFileBuffers((HANDLE)_get_osfhandle(file->fd)) ? 0 : -1;
#endif
}

/**
 * @brief 截断文件
 */
int xiyuan_fs_truncate(const char *path, off_t length) {
    return truncate(path, length);
}

/**
 * @brief 截断文件描述符
 */
int xiyuan_fs_ftruncate(xiyuan_fs_file_t *file, off_t length) {
    return ftruncate(file->fd, length);
}

/* ==================== 快捷函数 ==================== */

/**
 * @brief 读取文本文件
 */
char* xiyuan_fs_read_text(const char *path) {
    xiyuan_fs_file_t *file = xiyuan_fs_open(path, XIYUAN_FS_RDONLY);
    if (!file) return NULL;

    /* 获取文件大小 */
    off_t size = xiyuan_fs_seek(file, 0, SEEK_END);
    xiyuan_fs_seek(file, 0, SEEK_SET);

    char *content = (char*)xiyuan_malloc(size + 1);
    if (!content) {
        xiyuan_fs_close(file);
        return NULL;
    }

    ssize_t n = xiyuan_fs_read(file, content, size);
    xiyuan_fs_close(file);

    if (n < 0) {
        xiyuan_free(content);
        return NULL;
    }

    content[n] = '\0';
    return content;
}

/**
 * @brief 写入文本文件
 */
int xiyuan_fs_write_text(const char *path, const char *content) {
    xiyuan_fs_file_t *file = xiyuan_fs_open(path, XIYUAN_FS_WRONLY | XIYUAN_FS_CREATE | XIYUAN_FS_TRUNC);
    if (!file) return -1;

    ssize_t n = xiyuan_fs_write(file, content, xiyuan_strlen(content));
    xiyuan_fs_close(file);

    return n < 0 ? -1 : 0;
}

/**
 * @brief 读取二进制文件
 */
char* xiyuan_fs_read_binary(const char *path, size_t *size) {
    xiyuan_fs_file_t *file = xiyuan_fs_open(path, XIYUAN_FS_RDONLY);
    if (!file) return NULL;

    off_t fsize = xiyuan_fs_seek(file, 0, SEEK_END);
    xiyuan_fs_seek(file, 0, SEEK_SET);

    char *data = (char*)xiyuan_malloc(fsize + 1);
    if (!data) {
        xiyuan_fs_close(file);
        return NULL;
    }

    ssize_t n = xiyuan_fs_read(file, data, fsize);
    xiyuan_fs_close(file);

    if (n < 0) {
        xiyuan_free(data);
        return NULL;
    }

    if (size) *size = n;
    return data;
}

/**
 * @brief 写入二进制文件
 */
int xiyuan_fs_write_binary(const char *path, const char *data, size_t size) {
    xiyuan_fs_file_t *file = xiyuan_fs_open(path, XIYUAN_FS_WRONLY | XIYUAN_FS_CREATE | XIYUAN_FS_TRUNC);
    if (!file) return -1;

    ssize_t n = xiyuan_fs_write(file, data, size);
    xiyuan_fs_close(file);

    return n < 0 ? -1 : 0;
}

/* ==================== 目录操作 ==================== */

/**
 * @brief 打开目录
 */
xiyuan_fs_dir_t* xiyuan_fs_dir_open(const char *path) {
    DIR *dir = opendir(path);
    if (!dir) return NULL;

    xiyuan_fs_dir_t *d = (xiyuan_fs_dir_t*)xiyuan_malloc(sizeof(xiyuan_fs_dir_t));
    if (!d) {
        closedir(dir);
        return NULL;
    }

    d->dir = dir;
    d->path = xiyuan_strdup(path);
    d->entry_name = NULL;
    memset(&d->entry_stat, 0, sizeof(d->entry_stat));

    return d;
}

/**
 * @brief 关闭目录
 */
void xiyuan_fs_dir_close(xiyuan_fs_dir_t *dir) {
    if (!dir) return;
    if (dir->dir) closedir((DIR*)dir->dir);
    if (dir->path) xiyuan_free(dir->path);
    if (dir->entry_name) xiyuan_free(dir->entry_name);
    xiyuan_free(dir);
}

/**
 * @brief 读取目录条目
 */
const char* xiyuan_fs_dir_read(xiyuan_fs_dir_t *dir) {
    struct dirent *entry;
    struct stat st;
    char path[1024];

    if (!dir || !dir->dir) return NULL;

    if (dir->entry_name) {
        xiyuan_free(dir->entry_name);
        dir->entry_name = NULL;
    }

    while ((entry = readdir((DIR*)dir->dir)) != NULL) {
        /* 跳过 . 和 .. */
        if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0) {
            continue;
        }

        /* 获取条目信息 */
        snprintf(path, sizeof(path), "%s/%s", dir->path, entry->d_name);
        if (stat(path, &st) == 0) {
            dir->entry_stat.type = S_ISDIR(st.st_mode) ? XIYUAN_FS_DIRECTORY : XIYUAN_FS_REGULAR;
            dir->entry_stat.size = st.st_size;
            dir->entry_stat.mtime = st.st_mtime;
        }

        dir->entry_name = xiyuan_strdup(entry->d_name);
        return dir->entry_name;
    }

    return NULL;
}

/**
 * @brief 重置目录读取位置
 */
void xiyuan_fs_dir_rewind(xiyuan_fs_dir_t *dir) {
    if (dir && dir->dir) {
        rewinddir((DIR*)dir->dir);
    }
}

/**
 * @brief 列出目录
 */
char** xiyuan_fs_list(const char *path, const char *pattern, int flags) {
    xiyuan_fs_dir_t *dir = xiyuan_fs_dir_open(path);
    if (!dir) return NULL;

    char **entries = NULL;
    size_t count = 0;
    size_t alloc = 16;

    entries = (char**)xiyuan_malloc(alloc * sizeof(char*));

    const char *name;
    while ((name = xiyuan_fs_dir_read(dir)) != NULL) {
        /* 检查模式匹配 */
        if (pattern && fnmatch(pattern, name, 0) != 0) {
            continue;
        }

        /* 扩展空间 */
        if (count >= alloc) {
            alloc *= 2;
            char **new_entries = (char**)xiyuan_realloc(entries, alloc * sizeof(char*));
            if (new_entries) entries = new_entries;
        }

        entries[count++] = xiyuan_strdup(name);
    }

    xiyuan_fs_dir_close(dir);

    /* 添加结束标记 */
    if (entries) {
        entries[count] = NULL;
    }

    return entries;
}

/**
 * @brief 遍历目录
 */
int xiyuan_fs_walk(const char *path, int (*callback)(const char *path, xiyuan_fs_stat_t *st, void *data), void *data) {
    xiyuan_fs_dir_t *dir = xiyuan_fs_dir_open(path);
    if (!dir) return -1;

    int result = 0;
    const char *name;
    char full_path[1024];

    while ((name = xiyuan_fs_dir_read(dir)) != NULL) {
        snprintf(full_path, sizeof(full_path), "%s/%s", path, name);

        if (callback && callback(full_path, &dir->entry_stat, data) != 0) {
            result = -1;
            break;
        }

        /* 递归进入子目录 */
        if (dir->entry_stat.type == XIYUAN_FS_DIRECTORY) {
            if (xiyuan_fs_walk(full_path, callback, data) != 0) {
                result = -1;
                break;
            }
        }
    }

    xiyuan_fs_dir_close(dir);
    return result;
}

/* ==================== 临时文件 ==================== */

/**
 * @brief 生成临时文件名
 */
char* xiyuan_fs_tempnam(const char *dir, const char *prefix) {
    return tempnam(dir, prefix);
}

/**
 * @brief 创建临时文件
 */
xiyuan_fs_file_t* xiyuan_fs_tempfile(const char *dir) {
    char *tmpdir = dir ? xiyuan_strdup(dir) : xiyuan_strdup("/tmp");
    char *tmpl = xiyuan_fs_join(tmpdir, "xiyuan_XXXXXX");
    xiyuan_free(tmpdir);

    int fd = mkstemp(tmpl);
    if (fd < 0) {
        xiyuan_free(tmpl);
        return NULL;
    }

    xiyuan_fs_file_t *file = (xiyuan_fs_file_t*)xiyuan_malloc(sizeof(xiyuan_fs_file_t));
    if (!file) {
        close(fd);
        xiyuan_free(tmpl);
        return NULL;
    }

    file->fd = fd;
    file->path = tmpl;
    file->eof = false;
    file->error = false;

    return file;
}

/* ==================== 工具函数 ==================== */

const char* xiyuan_fs_getcwd(void) {
    static char buf[1024];
    return getcwd(buf, sizeof(buf));
}

int xiyuan_fs_chdir(const char *path) {
    return chdir(path);
}

int xiyuan_fs_mkdtemp(char *template) {
    return mkdtemp(template) ? 0 : -1;
}

int xiyuan_fs_access(const char *path, int mode) {
    return access(path, mode);
}

char* xiyuan_fs_getenv(const char *name) {
    return getenv(name);
}

int xiyuan_fs_setenv(const char *name, const char *value, int overwrite) {
    return setenv(name, value, overwrite);
}
