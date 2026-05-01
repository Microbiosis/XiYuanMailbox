# 汐源邮箱 Changelog

所有重要的版本更新将记录在此文件中。遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/) 规范。

## [v3.2.0] "Stellar" 星辰 - 2026-05-01

### 新增功能

#### Phase 3: 批处理与调度系统
- **XiYuanBatchOp** - 批量操作引擎
  - 支持最大并发数控制
  - 自动重试机制
  - 操作合并优化
  - 进度回调支持
- **XiYuanScheduler** - 任务调度器
  - 定时任务支持 (cron 表达式)
  - 延迟执行
  - 周期性任务
  - 任务取消功能
- **XiYuanQueue** - 优先级队列
  - 多优先级支持
  - FIFO/LIFO/优先级三种模式
  - 队列监控
  - 持久化选项

#### Phase 4: 数据分析与清理
- **XiYuanAnalyzer** - 数据分析引擎
  - 邮件统计分析
  - 趋势分析
  - 异常检测
  - 自定义指标
- **XiYuanQuota** - 配额管理
  - 存储配额跟踪
  - 配额预警
  - 配额使用报表
  - 配额策略配置
- **XiYuanCleanupWizard** - 清理向导
  - 智能清理建议
  - 安全删除机制
  - 回收站管理
  - 批量清理

#### Phase 5: 离线缓存与数据同步
- **XiYuanCache** - 本地缓存管理
  - 多种淘汰策略 (LRU/LFU/FIFO/TTL)
  - 持久化存储
  - 标签管理
  - 大小限制
- **XiYuanSync** - 多端同步引擎
  - 增量同步
  - 冲突解决 (5 种策略)
  - 版本追踪
  - 设备管理
- **XiYuanOffline** - 离线队列管理
  - 网络状态监控
  - 自动重试
  - 操作队列
  - 离线优先

#### Phase 6: 插件系统
- **XiYuanPlugin** - 插件管理器
  - 插件注册与发现
  - 生命周期管理
  - 沙箱隔离
  - 依赖管理
- **XiYuanStore** - 插件市场
  - 插件搜索
  - 安装/卸载
  - 版本管理
  - 评分系统

#### Phase 7: 数据导入导出
- **XiYuanImporter** - 导入引擎
  - EML 格式支持
  - MBOX 格式支持
  - CSV/JSON 格式支持
  - VCF/ICS 格式支持
  - 格式自动检测
- **XiYuanExporter** - 导出引擎
  - 多格式导出
  - 单文件/多文件模式
  - 自定义模板
  - 批量导出

#### Phase 8: 性能优化
- **XiYuanCacheOptimizer** - 缓存优化器
  - 热点分析
  - RLE 压缩
  - 预热策略
  - 优化建议
- **XiYuanConnectionPool** - 连接池管理
  - 连接复用
  - 健康检查
  - 负载均衡
  - 预热清理
- **XiYuanBatchOptimizer** - 批处理优化器
  - 操作合并
  - 自适应调度
  - 效率评分
  - 优化建议

#### Phase 9: 测试框架与 CI/CD
- **XiYuanTestRunner** - 测试运行器
  - 测试发现
  - 并行执行
  - TAP/JUnit 输出
  - 覆盖率收集
- **XiYuanCoverage** - 覆盖率工具
  - 多级别覆盖率
  - 多格式报告
  - 阈值检查
- **GitHub Actions CI/CD**
  - 多 Lua 版本测试
  - 覆盖率检查
  - 安全扫描
  - 自动发布

### 改进

- 核心模块测试覆盖率提升
- Lua 5.5 兼容性优化
- 错误处理增强
- 性能改进
- 代码质量提升

### 修复

- Lua 5.5 兼容性修复
  - `os.hostname()` 移除问题
  - `loadstring()` 移除问题
  - 数字索引修复
- JSON 解析修复
- HTML 模板解析修复
- 批量操作边界条件修复

### 文档

- README.md 全面更新
- API 文档完善
- 开发者指南更新
- CI/CD 配置完善

---

## [v3.1.0] "Moonlight" 月光 - 2024-12-01

### 新增功能

#### Phase 1: 核心系统重构
- **XiYuanConfig** - 配置管理系统
  - YAML/TOML/JSON 支持
  - 多环境配置
  - 热重载
  - 验证机制

- **XiYuanLog** - 日志系统
  - 多级别日志
  - 日志轮转
  - 多输出目标
  - 结构化日志

- **XiYuanEvent** - 事件系统
  - 事件发射器
  - 事件队列
  - 异步处理
  - 事件历史

- **XiYuanUtils** - 工具库
  - 字符串处理
  - 路径操作
  - 时间处理
  - 通用工具

- **XiYuanStrings** - 字符串工具
  - 格式化
  - 编码转换
  - 模板引擎
  - 验证

- **XiYuanPaths** - 路径工具
  - 跨平台路径
  - 目录操作
  - 路径规范化

#### Phase 2: 组织架构
- **XiYuanOrg** - 组织管理
  - 多账户支持
  - 文件夹结构
  - 标签系统
  - 搜索组织

- **XiYuanDB** - 数据库层
  - Schema 管理
  - 迁移系统
  - 查询构建器
  - 事务支持

### 安全特性

- **XiYuanTLS** - TLS 加密
  - 证书验证
  - SNI 支持
  - TLS 1.3 支持

- **XiYuanPGP** - PGP 加密
  - 密钥生成
  - 签名验证
  - 密钥导入导出

- **XiYuanBase64** - Base64 编解码

---

## [v3.0.0] "Ocean" 海洋 - 2024-09-01

### 重大变更

- 全新模块化架构
- Lua 5.4+ 支持
- 异步 I/O 支持
- 性能大幅提升

### 初始功能

- IMAP4 协议支持
- SMTP 发送支持
- POP3 协议支持
- MIME 邮件处理
- OAuth2 认证
- SQLite 数据存储
- 原生 UI 界面
- TUI 终端界面
- CLI 命令行工具

---

## 版本说明

### 版本号格式

`主版本.次版本.修订版本`

- **主版本**: 不兼容的 API 变更
- **次版本**: 向后兼容的功能新增
- **修订版本**: 向后兼容的问题修复

### 版本代号

| 代号 | 含义 | 版本 |
|------|------|------|
| Ocean | 海洋 - 基础奠定 | v3.0 |
| Moonlight | 月光 - 功能完善 | v3.1 |
| Stellar | 星辰 - 全面优化 | v3.2 |

### 术语表

| 术语 | 说明 |
|------|------|
| XiYuan | 汐源，项目名称 |
| Stellar | 星辰，当前版本代号 |
| Phase | 开发阶段 |
| BatchOp | 批量操作 |
| E2EE | 端到端加密 |
| PGP | 良好隐私加密 |
| TLS | 传输层安全 |
| IMAP | 互联网消息访问协议 |
| SMTP | 简单邮件传输协议 |
| POP3 | 邮局协议第3版 |

---

## 版本代号说明

XiYuan Mailbox 采用天象命名约定，每个版本代号代表不同的开发主题：

- **Ocean (v3.0)**: 海洋，基础奠定 - 构建核心邮件功能
- **Moonlight (v3.1)**: 月光，功能完善 - 丰富用户体验
- **Stellar (v3.2)**: 星辰，全面优化 - 性能与稳定性
