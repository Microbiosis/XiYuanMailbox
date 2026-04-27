# 配置管理指南

## 配置分层架构

```
读取优先级（从高到低）：
1. 环境变量    XIYUAN_EMAIL_SMTP_PASSWORD=xxx
2. 加密配置    config/secrets.enc
3. 明文配置    config/config.yaml
4. 默认值      代码中定义
```

## 文件结构

```
config/
├── loader.lua           # 配置加载器
├── config.yaml          # 明文配置（可提交Git）
├── secrets.yaml.example # 加密配置模板（可提交Git）
├── secrets.yaml         # 敏感配置明文（不提交）
├── secrets.enc          # 加密后的敏感配置（可提交Git）
└── secrets.key          # 解密密钥（不提交）
```

## 使用方法

### 1. Lua代码中使用

```lua
local config = require("config.loader")

-- 获取配置值
local theme = config.get("ui.theme", "dark")
local timeout = config.get_int("network.timeout", 30)
local debug = config.get_bool("debug.enabled", false)

-- 获取必需配置（不存在会报错）
local master_key = config.get_required("xiyuan.master_key")
```

### 2. 环境变量覆盖

```bash
# 格式：XIYUAN_<键名大写>
export XIYUAN_UI_THEME=light
export XIYUAN_NETWORK_TIMEOUT=60
```

### 3. 加密敏感配置

```bash
# 1. 从模板创建配置文件
cp config/secrets.yaml.example config/secrets.yaml

# 2. 编辑填入实际值
vim config/secrets.yaml

# 3. 加密
./scripts/encrypt_config.sh

# 4. 删除明文文件
rm config/secrets.yaml
```

### 4. 运行时指定密钥

```bash
# 方式1：环境变量
export XIYUAN_CONFIG_KEY="your-encryption-key"
./xiyuan start

# 方式2：密钥文件
echo "your-encryption-key" > config/secrets.key
./xiyuan start
```

## 安全建议

1. **开发环境**：使用明文配置 + 环境变量
2. **测试环境**：使用加密配置 + CI环境变量注入
3. **生产环境**：使用加密配置 + 密钥管理服务

## 配置项参考

| 配置键 | 说明 | 默认值 |
|--------|------|--------|
| xiyuan.master_key | 主密钥 | - |
| ui.theme | 界面主题 | dark |
| ui.language | 界面语言 | zh_CN |
| network.timeout | 网络超时(秒) | 30 |
| mail.page_size | 邮件分页 | 50 |
| log.level | 日志级别 | INFO |
