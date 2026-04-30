# data/ - 汐源邮箱运行时数据目录

本目录包含汐源邮箱运行时的数据文件。

## 目录结构

```
data/
├── accounts/      # 账户数据
│   └── <account_id>/
│       ├── profile.json
│       ├── credentials.enc
│       └── settings.toml
├── cache/         # 缓存文件
│   ├── messages/
│   ├── headers/
│   └── attachments/
└── index/         # 搜索索引
    └── <account_id>/
```

## 目录说明

### accounts/

存储用户账户的配置文件和凭证。

- `profile.json` - 账户基本信息
- `credentials.enc` - 加密的认证凭据
- `settings.toml` - 账户设置

### cache/

邮件缓存目录，用于提高访问速度。

- `messages/` - 邮件正文缓存
- `headers/` - 邮件头缓存
- `attachments/` - 附件缩略图缓存

### index/

全文搜索引擎索引文件。

## 权限

- 目录权限: 755
- 文件权限: 600
- credentials.enc: 600 (仅所有者可读写)

## 清理

定期清理缓存目录可以释放磁盘空间：

```bash
# 清理缓存
rm -rf data/cache/*

# 清理索引
rm -rf data/index/*
```
