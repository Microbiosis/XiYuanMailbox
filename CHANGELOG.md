# Changelog

所有重要的项目变更都将记录在此文件中。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)，
本项目遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [2.0.0] - 开发中

### 新增

#### 核心引擎
- `xiyuan_config` - 配置管理系统
- `xiyuan_log` - 日志系统
- `xiyuan_error` - 错误处理
- `xiyuan_event` - 事件总线
- `xiyuan_crypto` - 密码学模块
  - AES 加密
  - RSA 加密
  - HMAC 消息认证
  - 哈希函数 (MD5, SHA1, SHA256)
  - 安全随机数生成

#### 协议实现
- IMAP4rev1 客户端
  - 文件夹管理
  - 消息操作
  - 搜索功能
  - IDLE 推送
- SMTP 客户端
  - 邮件发送
  - 认证机制 (PLAIN, LOGIN, CRAM, XOAUTH2)
- POP3 客户端
- OAuth 2.0 认证
  - Google OAuth
  - Microsoft OAuth

#### 服务层
- `xiyuan_sync` - 同步服务
  - IMAP 增量同步
  - SMTP 草稿同步
  - 冲突解决
- `xiyuan_search` - 搜索引擎
  - 全文搜索
  - 查询构建器
  - 索引管理
- `xiyuan_contact` - 联系人服务

#### 用户界面
- Desktop GUI
  - Application 应用框架
  - Window 窗口管理
  - Layout 布局系统
  - Menu 菜单系统
  - Toolbar 工具栏
  - Shortcut 快捷键
  - Theme 主题系统
- TUI (Terminal UI)
  - Screen 屏幕管理
  - Widget 组件系统
  - Input 输入处理
  - Draw 绘图函数
  - Color 颜色管理
  - Box 布局盒子
- Widget 组件库
  - Button 按钮
  - Label 标签
  - Input 输入框
  - List 列表
  - Tree 树形控件
  - Dialog 对话框
  - Menu 菜单

#### C 扩展
- `xiyuan_socket` - Socket 网络
- `xiyuan_tls` - TLS/SSL
- `xiyuan_thread` - 多线程
- `xiyuan_dns` - DNS 解析
- `xiyuan_json` - JSON 编解码
- `xiyuan_regex` - 正则表达式
- `xiyuan_fs` - 文件系统

### 更改

- 项目架构升级为六层分离
- 统一 `xiyuan_` 命名规范
- 配置文件迁移至 TOML 格式

### 待完成

- [ ] GUI 界面完善
- [ ] TUI 界面完善
- [ ] 端到端加密
- [ ] 插件系统
- [ ] 单元测试覆盖
- [ ] 集成测试

## [1.0.0] - 2024-01-15

### 新增

- 初始版本
- IMAP 基础支持
- SMTP 基础支持
- 命令行界面

---

## 版本历史说明

- **Major**: 不兼容的 API 变更
- **Minor**: 新增功能，向后兼容
- **Patch**: Bug 修复，向后兼容

## 标签说明

- `[新增]` - 新增功能
- `[更改]` - 功能变更
- `[废弃]` - 即将废弃的功能
- `[修复]` - Bug 修复
- `[安全]` - 安全相关修复
- `[性能]` - 性能优化
- `[文档]` - 文档更新
- `[重构]` - 代码重构
- `[测试]` - 测试相关
- `[构建]` - 构建系统更新
- `[CI]` - CI/CD 更新
- `[待完成]` - 待完成功能
