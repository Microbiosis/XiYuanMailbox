# 系统环境快照

**快照时间**: 2026-05-02 01:51:50 CST (+0800)
**快照类型**: 系统环境记录

---

## 记录信息

| 属性 | 值 |
|------|-----|
| 快照时间 | 2026-05-02 01:51:50 CST |
| 时区 | Asia/Shanghai (+0800) |
| 快照生成 | 自动生成 |

---

## 系统时间

```
当前时间: 2026-05-02 01:51:50 CST +0800
时区设置: TZ=Asia/Shanghai
```

---

## 操作系统

| 属性 | 值 |
|------|-----|
| 主机名 | vefaas-7be2ukm8-m8rba4jgp1-d7q76co2e3736cg9eo50-sandbox |
| 内核版本 | Linux 5.15.120.byteatom-ck.13 |
| 系统架构 | x86_64 GNU/Linux |
| 构建日期 | Tue May 6 04:04:38 UTC 2025 |

---

## 硬件资源

### CPU

| 属性 | 值 |
|------|-----|
| 型号 | AMD EPYC 9Y24 96-Core Processor |
| 供应商 | AuthenticAMD |
| 核心数 | 1 (逻辑处理器) |
| 频率 | 2596.100 MHz |
| 缓存 | 1024 KB |
| 架构 | x86_64 |
| 特性 | fpu vme de pse tsc msr pae mce cx8 apic sep mtrr pge mca cmov pat pse36 clflush mmx fxsr sse sse2 ht syscall nx mmxext fxsr_opt pdpe1gb rdtscp lm constant_tsc rep_good nopl nonstop_tsc cpuid extd_apicid aperfmperf tsc_known_freq pni pclmulqdq ssse3 fma cx16 pcid sse4_1 sse4_2 x2apic movbe popcnt aes xsave avx f16c rdrand hypervisor lahf_lm cmp_legacy abm sse4a misalignsse 3dnowprefetch osvw topoext perfctr_core invpcid_single ssbd ibrs ibpb stibp vmmcall fsgsbase tsc_adjust bmi1 avx2 smep bmi2 erms invpcid avx512f avx512dq rdseed adx smap avx512ifma clflushopt clwb avx512cd sha_ni avx512bw avx512vl xsaveopt xsavec xgetbv1 xsaves avx512_bf16 clzero xsaveerptr wbnoinvd arat avx512vbmi umip pku ospke avx512_vbmi2 gfni vaes vpclmulqdq avx512_vnni avx512_bitalg avx512_vpopcntdq rdpid fsrm |

### 内存

| 属性 | 值 |
|------|-----|
| 总内存 | 7.9 GiB |
| 已使用 | 564 MiB |
| 可用 | 7.4 GiB |
| 共享 | 2.6 MiB |
| 缓冲区/缓存 | 2.1 GiB |
| 交换空间 | 0 B |

### 磁盘

| 文件系统 | 大小 | 已用 | 可用 | 使用率 | 挂载点 |
|----------|------|------|------|--------|--------|
| shm | 64M | 0 | 64M | 0% | /dev/shm |
| kataShared | 3.5T | 1.7T | 1.6T | 52% | / |
| tmpfs | 64M | 0 | 64M | 0% | /dev |
| tmpfs | 64M | 0 | 64M | 0% | /run |
| /dev/vda | 9.8G | 24K | 9.8G | 1% | /tmp/user |
| s3fs | 16E | 0 | 16E | 0% | /space |
| s3fs | 16E | 0 | 16E | 0% | /skills/user |

---

## 网络

| 属性 | 值 |
|------|-----|
| IP 地址 | 9.96.198.206, 169.254.103.164 |

---

## 用户信息

| 属性 | 值 |
|------|-----|
| 用户名 | root |
| 用户 ID | uid=0(root) |
| 组 ID | gid=0(root) |
| 组列表 | groups=0(root) |
| Shell | /bin/bash |
| 主目录 | /root |

---

## Lua 环境

### Lua 版本

| 属性 | 值 |
|------|-----|
| 版本 | Lua 5.5.0 |
| 版权 | Copyright (C) 1994-2025 Lua.org, PUC-Rio |
| 可执行文件 | /usr/local/bin/lua |

### Lua 模块路径

```
/usr/local/share/lua/5.5/?.lua
/usr/local/share/lua/5.5/?/init.lua
/usr/local/lib/lua/5.5/?.lua
/usr/local/lib/lua/5.5/?/init.lua
./?.lua
./?/init.lua
```

### Lua 标准库

| 库 | 状态 |
|----|------|
| io | 已加载 |
| table | 已加载 |
| os | 已加载 |
| coroutine | 已加载 |
| arg | 已加载 |
| debug | 已加载 |
| utf8 | 已加载 |
| package | 已加载 |
| string | 已加载 |
| math | 已加载 |

---

## 环境变量

### Coze 平台变量

| 变量 | 说明 |
|------|------|
| COZE_PROJECT_ID | 项目 ID |
| COZE_PROJECT_NAME | 项目名称 (汐源邮箱) |
| COZE_PROJECT_SPACE_ID | 工作空间 ID |
| COZE_PROJECT_DOMAIN_DEFAULT | 项目域名 |
| COZE_WORKSPACE_PATH | 工作空间路径 (/workspace/projects) |
| COZE_LOOP_BASE_URL | API 基础 URL |
| COZE_SUPABASE_URL | Supabase URL |
| COZE_BUCKET_NAME | 对象存储桶名 |

### 数据库变量

| 变量 | 值 |
|------|-----|
| PGDATABASE | postgres |
| PGHOST | cp-charm-snow-224a1c94.pg4.aidap-global.cn-beijing.volces.com |
| PGPORT | 5432 |
| PGUSER | postgres |
| PGSSLMODE | require |
| PGCHANNELBINDING | require |

### 工作负载变量

| 变量 | 说明 |
|------|------|
| _FAAS_FUNC_ID | 函数 ID |
| _FAAS_INSTANCE_NAME | 实例名称 |
| _FAAS_INSTANCE_VCPU | 实例 CPU (4000m) |
| _FAAS_INSTANCE_MEMORY | 实例内存 (8192 MB) |
| _FAAS_RUNTIME_PORT | 运行时端口 (9000) |
| _FAAS_MAX_CONCURRENCY | 最大并发 (100) |

### 运行时变量

| 变量 | 值 |
|------|-----|
| LANGUAGE | (空) |
| LC_ALL | (空) |
| LC_CTYPE | C.UTF-8 |
| PYTHONIOENCODING | utf-8 |
| PYTHONUNBUFFERED | True |
| GOMAXPROCS | 4 |

---

## 工作目录

| 属性 | 值 |
|------|-----|
| 当前目录 | /workspace/projects |
| 临时目录 | /tmp/user |
| 日志目录 | /app/work/logs/bypass |
| 运行时目录 | /tmp |

---

## 快捷路径

| 路径 | 说明 |
|------|------|
| /workspace/projects | 工作空间根目录 |
| /workspace/projects/XiYuanMailbox | 项目目录 |
| /space | 对象存储挂载点 |
| /skills/user | 用户技能目录 |
| /tmp/user | 临时用户目录 |
| /dev/shm | 共享内存 |

---

## 快照记录

| 记录时间 | 说明 |
|----------|------|
| 2026-05-02 01:51:50 | 系统环境快照记录 |

---

*此文件记录系统环境快照，由系统自动生成*
