# 汐源邮箱 - 5分钟入门

## 第一步：下载项目

```bash
git clone <项目地址>
cd xiyuan
```

## 第二步：运行（Linux/macOS）

```bash
# 查看版本
./lua bin/xiyuan.lua version

# 查看帮助
./lua bin/xiyuan.lua help

# 环境检测
./lua bin/xiyuan.lua doctor
```

## 第三步：配置邮箱

```bash
# 添加账户（交互式）
./lua bin/xiyuan.lua account add

# 或直接编辑配置文件
vim config/config.yaml
```

## 第四步：使用

| 命令 | 说明 |
|------|------|
| `./lua bin/xiyuan.lua list` | 列出邮件 |
| `./lua bin/xiyuan.lua folders` | 文件夹列表 |
| `./lua bin/xiyuan.lua read 1` | 读取第1封邮件 |
| `./lua bin/xiyuan.lua search "关键词"` | 搜索邮件 |
| `./lua bin/xiyuan.lua send` | 发送邮件 |

## Windows 用户

详见 [WINDOWS.md](WINDOWS.md)

## 需要帮助？

```bash
./lua bin/xiyuan.lua help      # 帮助
./lua bin/xiyuan.lua doctor    # 检测环境问题
```
