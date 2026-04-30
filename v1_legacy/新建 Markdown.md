## 汐源邮箱 XiYuan Mailbox v2.0 重写方案

---

## 一、项目概述

| 项目        | 内容                      |
| --------- | ----------------------- |
| **项目名称**  | XiYuan Mailbox (汐源邮箱)   |
| **主版本**   | v2.0                    |
| **技术栈**   | Lua 5.5 + C/C++ 扩展      |
| **目标平台**  | Linux / macOS / Windows |
| **UI 类型** | TUI + 原生 Desktop GUI    |

---

## 二、整体架构

```
┌─────────────────────────────────────────────────────────────┐
│                        用户界面层                            │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │
│  │     TUI    │  │   Desktop   │  │   Scripts   │          │
│  │   终端界面  │  │   桌面界面   │  │   脚本接口   │          │
│  └─────────────┘  └─────────────┘  └─────────────┘          │
├─────────────────────────────────────────────────────────────┤
│                        业务逻辑层                            │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐        │
│  │ Account  │ │ Mailbox  │ │ Contacts │ │ Calendar │        │
│  │  账户管理 │ │ 邮件操作  │ │  联系人   │ │  日历    │        │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘        │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐        │
│  │  Search  │ │  Filter  │ │   Sync   │ │ Security │        │
│  │   搜索   │ │  过滤规则  │ │   同步   │ │  安全    │        │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘        │
├─────────────────────────────────────────────────────────────┤
│                        协议服务层                            │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │   IMAP   │ │   SMTP   │ │   POP3   │ │   OAuth  │       │
│  │  邮件收取 │ │  邮件发送 │ │  备用收取  │ │  认证    │       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
├─────────────────────────────────────────────────────────────┤
│                        数据存储层                            │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │  Maildir │ │   Cache  │ │   Index  │ │   DB     │       │
│  │  邮件存储 │ │  缓存管理  │ │  索引系统  │ │  配置库  │       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
├─────────────────────────────────────────────────────────────┤
│                        核心引擎层                            │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │  Config  │ │   Log    │ │  Event   │ │  Thread  │       │
│  │  配置管理 │ │  日志系统  │ │  事件总线  │ │  线程池  │       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐                    │
│  │   MIME   │ │   DNS    │ │  Crypto  │                    │
│  │  邮件解析 │ │  域名解析  │ │  加密库  │                    │
│  └──────────┘ └──────────┘ └──────────┘                    │
├─────────────────────────────────────────────────────────────┤
│                       平台抽象层                            │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │    FS    │ │   Net    │ │  Config  │ │   IPC    │       │
│  │ 文件系统  │ │  网络接口  │ │  系统配置  │ │  进程通信  │       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
├─────────────────────────────────────────────────────────────┤
│                      C/C++ 扩展层                           │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐       │
│  │ xy_socket│ │ xy_tls   │ │ xy_thread│ │  xy_dns  │       │
│  │  网络I/O  │ │  TLS加密  │ │  多线程   │ │  DNS解析  │       │
│  └──────────┘ └──────────┘ └──────────┘ └──────────┘       │
│  ┌──────────┐ ┌──────────┐                                  │
│  │  xy_json │ │  xy_regex│                                  │
│  │  JSON    │ │  正则引擎  │                                  │
│  └──────────┘ └──────────┘                                  │
└─────────────────────────────────────────────────────────────┘
```

---

## 三、目录结构

```
xiyuan/
│
├── bin/                        # 可执行入口
│   ├── xiyuan.lua             # Unix/Linux/macOS 入口
│   └── xiyuan.bat             # Windows 入口
│
├── src/                        # 核心源码
│   │
│   ├── core/                   # ===== 核心引擎层 =====
│   │   ├── init.lua           # 核心初始化
│   │   ├── _config/           # 配置管理
│   │   │   ├── loader.lua     # 配置加载器
│   │   │   ├── validator.lua # 配置验证
│   │   │   └── schema.lua     # 配置 schema
│   │   │
│   │   ├── _log/              # 日志系统
│   │   │   ├── logger.lua     # 日志主类
│   │   │   ├── writer.lua     # 日志输出
│   │   │   ├── rotation.lua   # 日志轮转
│   │   │   └── level.lua      # 日志级别
│   │   │
│   │   ├── _event/            # 事件总线
│   │   │   ├── emitter.lua    # 事件发射器
│   │   │   ├── listener.lua   # 事件监听
│   │   │   └── hook.lua       # 钩子系统
│   │   │
│   │   ├── _error/           # 错误处理
│   │   │   ├── error.lua      # 错误基类
│   │   │   ├── codes.lua      # 错误码定义
│   │   │   └── handler.lua    # 错误处理器
│   │   │
│   │   ├── _thread/          # 线程管理
│   │   │   ├── pool.lua       # 线程池
│   │   │   ├── worker.lua     # 工作线程
│   │   │   └── queue.lua      # 任务队列
│   │   │
│   │   └── _utils/          # 核心工具
│   │       ├── time.lua       # 时间工具
│   │       ├── path.lua       # 路径工具
│   │       ├── table.lua      # 表工具
│   │       └── string.lua     # 字符串工具
│   │
│   ├── protocol/              # ===== 协议服务层 =====
│   │   ├── init.lua
│   │   │
│   │   ├── _imap/            # IMAP 协议
│   │   │   ├── client.lua     # IMAP 客户端
│   │   │   ├── parser.lua     # 响应解析器
│   │   │   ├── command.lua    # 命令封装
│   │   │   ├── folder.lua     # 文件夹操作
│   │   │   ├── message.lua   # 消息操作
│   │   │   ├── search.lua     # 搜索命令
│   │   │   └── idle.lua       # IDLE 机制
│   │   │
│   │   ├── _smtp/           # SMTP 协议
│   │   │   ├── client.lua     # SMTP 客户端
│   │   │   ├── parser.lua     # 响应解析器
│   │   │   ├── command.lua    # 命令封装
│   │   │   ├── auth.lua       # 认证机制
│   │   │   └── mime.lua       # MIME 构建
│   │   │
│   │   ├── _pop3/          # POP3 协议
│   │   │   ├── client.lua     # POP3 客户端
│   │   │   ├── parser.lua     # 响应解析器
│   │   │   └── command.lua    # 命令封装
│   │   │
│   │   ├── _oauth/          # OAuth 认证
│   │   │   ├── oauth2.lua     # OAuth2 实现
│   │   │   ├── token.lua      # Token 管理
│   │   │   └── providers.lua   # 第三方支持
│   │   │
│   │   └── _mime/           # MIME 编解码
│   │       ├── encode.lua      # 编码
│   │       ├── decode.lua      # 解码
│   │       ├── parser.lua     # MIME 解析
│   │       └── types.lua      # 内容类型
│   │
│   ├── service/               # ===== 业务逻辑层 =====
│   │   ├── init.lua
│   │   │
│   │   ├── _account/        # 账户管理
│   │   │   ├── manager.lua    # 账户管理器
│   │   │   ├── provider.lua   # 邮件服务商
│   │   │   ├── profile.lua    # 账户配置
│   │   │   └── credential.lua # 凭证管理
│   │   │
│   │   ├── _mailbox/        # 邮箱操作
│   │   │   ├── inbox.lua      # 收件箱
│   │   │   ├── outbox.lua     # 发件箱
│   │   │   ├── draft.lua      # 草稿箱
│   │   │   ├── trash.lua      # 垃圾箱
│   │   │   └── folder.lua     # 自定义文件夹
│   │   │
│   │   ├── _message/        # 邮件操作
│   │   │   ├── fetch.lua      # 获取邮件
│   │   │   ├── send.lua       # 发送邮件
│   │   │   ├── move.lua       # 移动邮件
│   │   │   ├── copy.lua       # 复制邮件
│   │   │   ├── delete.lua     # 删除邮件
│   │   │   └── flag.lua       # 标记操作
│   │   │
│   │   ├── _contact/        # 联系人
│   │   │   ├── manager.lua    # 联系管理器
│   │   │   ├── group.lua      # 联系人组
│   │   │   └── import.lua     # 导入导出
│   │   │
│   │   ├── _sync/           # 同步服务
│   │   │   ├── engine.lua     # 同步引擎
│   │   │   ├── delta.lua      # 增量同步
│   │   │   ├── conflict.lua   # 冲突处理
│   │   │   └── watcher.lua    # 变更监控
│   │   │
│   │   ├── _search/         # 搜索服务
│   │   │   ├── engine.lua     # 搜索引擎
│   │   │   ├── query.lua      # 查询解析
│   │   │   ├── index.lua      # 索引管理
│   │   │   └── filter.lua     # 过滤器
│   │   │
│   │   └── _filter/         # 规则过滤
│   │       ├── rule.lua       # 规则定义
│   │       ├── action.lua     # 动作执行
│   │       └── manager.lua    # 规则管理
│   │
│   ├── storage/               # ===== 数据存储层 =====
│   │   ├── init.lua
│   │   │
│   │   ├── _maildir/       # Maildir 存储
│   │   │   ├── maildir.lua    # Maildir 主类
│   │   │   ├── message.lua    # 邮件文件操作
│   │   │   ├── lock.lua       # 锁机制
│   │   │   └── courier.lua    # courier 兼容
│   │   │
│   │   ├── _cache/         # 缓存管理
│   │   │   ├── cache.lua      # 缓存主类
│   │   │   ├── lru.lua        # LRU 淘汰
│   │   │   └── memory.lua     # 内存缓存
│   │   │
│   │   ├── _index/         # 索引系统
│   │   │   ├── indexer.lua    # 索引器
│   │   │   ├── segment.lua    # 索引分段
│   │   │   ├── inverted.lua   # 倒排索引
│   │   │   └── query.lua      # 索引查询
│   │   │
│   │   └── _db/            # 数据库
│   │       ├── db.lua         # 数据库主类
│   │       ├── account.lua    # 账户表
│   │       ├── folder.lua    # 文件夹表
│   │       └── settings.lua   # 设置表
│   │
│   ├── crypto/               # ===== 加密层 =====
│   │   ├── init.lua
│   │   ├── hash.lua          # 哈希算法
│   │   ├── hmac.lua          # HMAC
│   │   ├── aes.lua           # AES 加密
│   │   ├── rsa.lua           # RSA 加密
│   │   └── tls.lua           # TLS 会话
│   │
│   ├── ext/                   # ===== C/C++ 扩展层 =====
│   │   ├── init.lua          # 扩展加载器
│   │   │
│   │   ├── c/                # C 扩展源码
│   │   │   ├── socket/       # 网络扩展
│   │   │   │   ├── socket.c
│   │   │   │   ├── socket.h
│   │   │   │   ├── tcp.c
│   │   │   │   ├── udp.c
│   │   │   │   └── timeout.c
│   │   │   │
│   │   │   ├── tls/          # TLS 扩展
│   │   │   │   ├── tls.c
│   │   │   │   ├── context.c
│   │   │   │   ├── session.c
│   │   │   │   └── certificate.c
│   │   │   │
│   │   │   ├── json/         # JSON 扩展
│   │   │   │   ├── json.c
│   │   │   │   └── json.h
│   │   │   │
│   │   │   ├── dns/          # DNS 扩展
│   │   │   │   ├── dns.c
│   │   │   │   └── resolver.c
│   │   │   │
│   │   │   └── fs/          # 文件系统扩展
│   │   │       ├── fs.c
│   │   │       └── watcher.c
│   │   │
│   │   ├── cpp/              # C++ 扩展源码
│   │   │   ├── thread/       # 线程扩展
│   │   │   │   ├── thread.cpp
│   │   │   │   ├── lane.cpp
│   │   │   │   ├── linda.cpp
│   │   │   │   └── queue.cpp
│   │   │   │
│   │   │   └── async/        # 异步扩展
│   │   │       ├── async.cpp
│   │   │       └── epoll.cpp
│   │   │
│   │   └── headers/          # 第三方头文件
│   │       ├── openssl/
│   │       ├── lua5.5/
│   │       └── sdl2/
│   │
│   ├── vendors/               # ===== 第三方 Lua 库 =====
│   │   ├── ltn12.lua         # 数据流
│   │   ├── url.lua           # URL 解析
│   │   ├── headers.lua       # HTTP 头
│   │   └── 66n/
│   │       ├── lfs.lua       # LuaFileSystem
│   │       └── mime.lua      # MIME
│   │
│   └── _main.lua             # 核心主入口
│
├── gui/                       # ===== 用户界面层 =====
│   │
│   ├── tui/                  # ===== 终端用户界面 =====
│   │   ├── main.lua          # TUI 主入口
│   │   ├── app.lua           # TUI 应用
│   │   ├── run.lua          # 运行循环
│   │   │
│   │   ├── view/            # 视图
│   │   │   ├── mailbox.lua   # 邮箱视图
│   │   │   ├── reader.lua   # 阅读视图
│   │   │   ├── compose.lua  # 编辑视图
│   │   │   ├── contact.lua   # 联系人视图
│   │   │   ├── search.lua   # 搜索视图
│   │   │   └── settings.lua # 设置视图
│   │   │
│   │   ├── widget/          # 组件
│   │   │   ├── box.lua       # 容器
│   │   │   ├── text.lua      # 文本
│   │   │   ├── input.lua     # 输入框
│   │   │   ├── button.lua    # 按钮
│   │   │   ├── list.lua      # 列表
│   │   │   ├── table.lua     # 表格
│   │   │   ├── modal.lua     # 弹窗
│   │   │   ├── progress.lua  # 进度条
│   │   │   └── statusbar.lua # 状态栏
│   │   │
│   │   ├── style/           # 样式
│   │   │   ├── colors.lua    # 颜色
│   │   │   ├── border.lua    # 边框
│   │   │   └── theme.lua     # 主题
│   │   │
│   │   └── layout/          # 布局
│   │       ├── vbox.lua      # 垂直布局
│   │       ├── hbox.lua      # 水平布局
│   │       └── grid.lua      # 网格布局
│   │
│   └── desktop/             # ===== 原生桌面界面 =====
│       ├── main.lua          # 桌面主入口
│       ├── app.lua           # 桌面应用
│       ├── run.lua          # 主循环
│       │
│       ├── renderer/        # 渲染引擎
│       │   ├── renderer.lua   # 主渲染器
│       │   ├── canvas.lua     # 画布
│       │   ├── texture.lua    # 纹理管理
│       │   ├── font.lua       # 字体渲染
│       │   ├── draw.lua       # 绘图原语
│       │   └── blend.lua      # 混合模式
│       │
│       ├── platform/        # 平台实现
│       │   ├── init.lua       # 平台检测
│       │   ├── sdl2/         # SDL2 实现
│       │   │   ├── init.lua
│       │   │   ├── window.lua
│       │   │   ├── input.lua
│       │   │   ├── event.lua
│       │   │   └── opengl.lua
│       │   │
│       │   ├── wayland/     # Wayland (Linux)
│       │   │   └── init.lua
│       │   │
│       │   └── win32/       # Win32 (Windows)
│       │       └── init.lua
│       │
│       ├── widget/          # 基础组件
│       │   ├── widget.lua     # 组件基类
│       │   ├── button.lua     # 按钮
│       │   ├── checkbox.lua   # 复选框
│       │   ├── radio.lua      # 单选框
│       │   ├── input.lua      # 输入框
│       │   ├── textarea.lua   # 多行文本
│       │   ├── dropdown.lua  # 下拉框
│       │   ├── slider.lua    # 滑块
│       │   ├── scroll.lua    # 滚动条
│       │   ├── list.lua      # 列表
│       │   ├── tree.lua      # 树形
│       │   ├── modal.lua     # 弹窗
│       │   ├── menu.lua      # 菜单
│       │   ├── tooltip.lua   # 提示
│       │   └── icon.lua      # 图标
│       │
│       ├── component/       # 业务组件
│       │   │
│       │   ├── sidebar/     # 侧边栏
│       │   │   ├── sidebar.lua
│       │   │   ├── folder_tree.lua
│       │   │   ├── account_list.lua
│       │   │   ├── quick_action.lua
│       │   │   └── user_avatar.lua
│       │   │
│       │   ├── maillist/   # 邮件列表
│       │   │   ├── maillist.lua
│       │   │   ├── mail_item.lua
│       │   │   ├── mail_preview.lua
│       │   │   ├── bulk_select.lua
│       │   │   ├── sort_header.lua
│       │   │   └── virtual_scroll.lua
│       │   │
│       │   ├── mailview/   # 邮件阅读
│       │   │   ├── mailview.lua
│       │   │   ├── mail_header.lua
│       │   │   ├── mail_body.lua
│       │   │   ├── mail_action.lua
│       │   │   ├── attachment_bar.lua
│       │   │   ├── attachment_item.lua
│       │   │   └── reply_editor.lua
│       │   │
│       │   ├── composer/   # 邮件编辑
│       │   │   ├── composer.lua
│       │   │   ├── to_field.lua
│       │   │   ├── cc_field.lua
│       │   │   ├── subject.lua
│       │   │   ├── editor.lua
│       │   │   ├── toolbar.lua
│       │   │   ├── attach_panel.lua
│       │   │   └── draft_auto.lua
│       │   │
│       │   ├── contact/    # 联系人
│       │   │   ├── contact_list.lua
│       │   │   ├── contact_card.lua
│       │   │   └── contact_edit.lua
│       │   │
│       │   └── settings/   # 设置面板
│       │       ├── settings.lua
│       │       ├── account_set.lua
│       │       ├── appearance.lua
│       │       ├── privacy.lua
│       │       ├── shortcut.lua
│       │       └── about.lua
│       │
│       ├── theme/         # 主题系统
│       │   ├── theme.lua     # 主题基类
│       │   ├── light.lua     # 浅色主题
│       │   ├── dark.lua      # 深色主题
│       │   ├── proton.lua    # Proton 风格
│       │   └── variables.lua # CSS 变量
│       │
│       ├── animation/     # 动画系统
│       │   ├── anim.lua       # 动画基类
│       │   ├── tween.lua      # 缓动动画
│       │   ├── transition.lua # 过渡动画
│       │   └── layout.lua     # 布局动画
│       │
│       ├── effect/        # 视觉效果
│       │   ├── shadow.lua     # 阴影
│       │   ├── blur.lua       # 模糊
│       │   ├── gradient.lua   # 渐变
│       │   └── border.lua     # 边框
│       │
│       └── i18n/         # 国际化
│           ├── i18n.lua
│           ├── zh_cn.lua
│           ├── en_us.lua
│           └── ja_jp.lua
│
├── config/                   # ===== 配置文件 =====
│   ├── default.lua          # 默认配置
│   ├── account.lua          # 账户配置示例
│   └── theme.lua            # 主题配置
│
├── data/                     # ===== 运行时数据 =====
│   ├── accounts/            # 账户数据
│   ├── cache/               # 缓存
│   ├── index/               # 搜索索引
│   └── log/                 # 日志文件
│
├── tests/                    # ===== 测试 =====
│   ├── unit/               # 单元测试
│   ├── integration/        # 集成测试
│   └── fixtures/           # 测试数据
│
├── build/                    # ===== 构建 =====
│   ├── Makefile            # Unix 构建
│   ├── CMakeLists.txt       # CMake 构建
│   ├── build.sh            # 构建脚本
│   └── package/            # 打包配置
│
├── docs/                     # ===== 文档 =====
│   ├── README.md
│   ├── ARCHITECTURE.md
│   └── API.md
│
├── SPEC.md                   # 项目规格
├── LICENSE                   # 许可证
└── VERSION                   # 版本号
```

---

## 四、模块依赖关系

```
                    ┌──────────────────────────────────────────────────────┐
                    │                      GUI 层                          │
                    │   ┌─────────┐    ┌───────────┐    ┌─────────────┐   │
                    │   │   TUI   │    │  Desktop  │    │   Scripts   │   │
                    │   └────┬────┘    └─────┬─────┘    └──────┬──────┘   │
                    └────────┼───────────────┼─────────────────┼──────────┘
                             │               │                 │
                             └───────────────┼─────────────────┘
                                             │
                    ┌────────────────────────┴────────────────────────┐
                    │                    API 层                          │
                    │              (xyuan.api.*)                        │
                    │   account | mailbox | message | contact | sync    │
                    └────────────────────────┬─────────────────────────┘
                                             │
                    ┌────────────────────────┴─────────────────────────┐
                    │                   业务层                          │
                    │              (xyuan.service.*)                   │
                    │   account | mailbox | sync | search | filter       │
                    └────────────────────────┬─────────────────────────┘
                                             │
                    ┌────────────────────────┴─────────────────────────┐
                    │                   协议层                          │
                    │              (xyuan.protocol.*)                  │
                    │           imap | smtp | pop3 | mime              │
                    └────────────────────────┬─────────────────────────┘
                                             │
         ┌───────────────────────────────────┼───────────────────────────┐
         │                                   │                           │
┌────────┴────────┐                  ┌────────┴────────┐          ┌────────┴────────┐
│   存储层        │                  │   加密层        │          │   核心层         │
│(xyuan.storage) │                  │ (xyuan.crypto) │          │  (xyuan.core)   │
│ maildir|cache │                  │ hash|crypto|tls │          │ config|log|event│
└────────┬───────┘                  └────────┬────────┘          └────────┬────────┘
         │                                   │                           │
         └───────────────────────────────────┼───────────────────────────┘
                                             │
                    ┌────────────────────────┴─────────────────────────┐
                    │              C/C++ 扩展层 (xyuan.ext)             │
                    │      socket | tls | thread | json | dns | fs      │
                    └────────────────────────┬─────────────────────────┘
                                             │
                    ┌────────────────────────┴─────────────────────────┐
                    │                 第三方 Lua 库                      │
                    │      ltn12 | url | mime | lfs                     │
                    └──────────────────────────────────────────────────┘
```

---

## 五、核心模块详细设计

### 5.1 核心层 (core)

| 模块        | 职责                | 核心 API                                                  |
| --------- | ----------------- | ------------------------------------------------------- |
| `_config` | 配置加载、验证、schema 管理 | `load()`, `save()`, `get()`, `set()`, `validate()`      |
| `_log`    | 分级日志、输出控制、轮转      | `debug()`, `info()`, `warn()`, `error()`, `set_level()` |
| `_event`  | 事件总线、发布订阅、钩子      | `emit()`, `on()`, `once()`, `off()`, `hook()`           |
| `_error`  | 错误码、错误处理、异常       | `new()`, `raise()`, `catch()`, `codes.*`                |
| `_thread` | 线程池、任务队列、协程       | `submit()`, `await()`, `schedule()`                     |
| `_utils`  | 通用工具函数            | `time.*`, `path.*`, `table.*`, `string.*`               |

### 5.2 协议层 (protocol)

| 模块       | 职责            | 核心 API                                                              |
| -------- | ------------- | ------------------------------------------------------------------- |
| `_imap`  | IMAP4rev1 客户端 | `connect()`, `login()`, `select()`, `fetch()`, `search()`, `idle()` |
| `_smtp`  | SMTP 客户端      | `connect()`, `auth()`, `send()`, `quit()`                           |
| `_pop3`  | POP3 客户端      | `connect()`, `auth()`, `list()`, `retr()`, `dele()`                 |
| `_oauth` | OAuth2 认证     | `authorize()`, `token()`, `refresh()`, `revoke()`                   |
| `_mime`  | MIME 编解码      | `encode()`, `decode()`, `parse()`, `build()`                        |

### 5.3 业务层 (service)

| 模块         | 职责            | 核心 API                                                                |
| ---------- | ------------- | --------------------------------------------------------------------- |
| `_account` | 账户 CRUD、服务商检测 | `add()`, `remove()`, `update()`, `list()`, `detect_provider()`        |
| `_mailbox` | 邮箱操作、文件夹管理    | `get_folder()`, `create_folder()`, `delete_folder()`, `move_folder()` |
| `_message` | 邮件收发、标记、移动    | `fetch()`, `send()`, `move()`, `copy()`, `delete()`, `flag()`         |
| `_contact` | 联系人管理、分组      | `add()`, `remove()`, `update()`, `search()`, `import()`, `export()`   |
| `_sync`    | 多端同步、冲突处理     | `start_sync()`, `stop_sync()`, `get_delta()`, `resolve_conflict()`    |
| `_search`  | 全文搜索、过滤器      | `index()`, `search()`, `filter()`, `reindex()`                        |
| `_filter`  | 邮件规则、自动处理     | `add_rule()`, `remove_rule()`, `apply_rules()`                        |

### 5.4 存储层 (storage)

| 模块         | 职责           | 核心 API                                        |
| ---------- | ------------ | --------------------------------------------- |
| `_maildir` | Maildir 格式存储 | `put()`, `get()`, `del()`, `list()`, `lock()` |
| `_cache`   | LRU 内存缓存     | `get()`, `set()`, `clear()`, `stats()`        |
| `_index`   | 倒排索引搜索       | `add()`, `remove()`, `search()`, `optimize()` |
| `_db`      | SQLite 配置存储  | `query()`, `execute()`, `transaction()`       |

### 5.5 C/C++ 扩展层 (ext)

| 扩展          | 源文件                                   | 功能                    |
| ----------- | ------------------------------------- | --------------------- |
| `xy_socket` | `socket.c`, `tcp.c`, `udp.c`          | 非阻塞 TCP/UDP，高性能 I/O   |
| `xy_tls`    | `tls.c`, `context.c`, `session.c`     | TLS 1.3 握手，加密传输       |
| `xy_thread` | `thread.cpp`, `lane.cpp`, `linda.cpp` | Lua 协程多线程， linda 消息队列 |
| `xy_json`   | `json.c`                              | 快速 JSON 解析/序列化        |
| `xy_dns`    | `dns.c`, `resolver.c`                 | 异步 DNS 解析，缓存          |
| `xy_fs`     | `fs.c`, `watcher.c`                   | 文件系统监控，原子操作           |

---

## 六、GUI 组件详细设计

### 6.1 Desktop 布局 (Proton Mail 风格)

```
┌──────────────────────────────────────────────────────────────────────────┐
│  ┌─────────┐                                            ┌─────────────┐ │
│  │  Logo   │  Search ────────────────────────  [🔔] [⚙️] │  Avatar ▼  │ │
│  └─────────┘                                            └─────────────┘ │
├────────────┬─────────────────────────────────────────────┬───────────────┤
│            │                                             │               │
│  ┌──────┐  │  ┌─────────────────────────────────────┐  │               │
│  │Compose│  │  │ From    │ Subject    │ Date │ 📎   │  │               │
│  └──────┘  │  ├─────────────────────────────────────┤  │               │
│            │  │ ☐ │ ★ │ 📧  │ Title of email...    │  │  ┌─────────┐ │
│  ┌──────┐  │  │    │   │     │ Preview text here... │  │  │  邮件    │ │
│  │Inbox │  │  │    │   │     │                      │  │  │  内容    │ │
│  │ 123  │  │  ├────┼───┼─────┼──────────────────────┤  │  │  显示    │ │
│  ├──────┤  │  │ ☐ │ ★ │ 📧  │ Another email...     │  │  │  区域    │ │
│  │Sent  │  │  │    │   │     │                      │  │  │          │ │
│  ├──────┤  │  ├────┼───┼─────┼──────────────────────┤  │  │          │ │
│  │Drafts│  │  │ ☐ │ ★ │ 📧  │ Third email...       │  │  │          │ │
│  ├──────┤  │  │    │   │     │                      │  │  │          │ │
│  │Trash │  │  └─────────────────────────────────────┘  │  └─────────┘ │
│  ├──────┤  │                                             │               │
│  │⭐Star │  │  [+ 收件人]  [主题] ────────────────────   │               │
│  ├──────┤  │  ┌─────────────────────────────────────┐  │               │
│  │ Labels│  │  │                                     │  │               │
│  │  ├───│  │  │         邮件正文编辑区域              │  │               │
│  │  │工作│  │  │                                     │  │               │
│  │  │个人│  │  │                                     │  │               │
│  │  └───│  │  └─────────────────────────────────────┘  │               │
│  └──────┘  │  [附件] [发送]                                      │               │
│            │                                             │               │
├────────────┴─────────────────────────────────────────────┴───────────────┤
│  已连接 │ 3 个账户 │ 最后同步: 刚刚 │ 简体中文 ▼                        │
└──────────────────────────────────────────────────────────────────────────┘
```

### 6.2 组件状态定义

**邮件项状态:**

```lua
MailItemState = {
    UNREAD = "unread",      -- 未读
    READ = "read",          -- 已读
    STARRED = "starred",    -- 星标
    FLAGGED = "flagged",    -- 标记
    DRAFT = "draft",        -- 草稿
    SENT = "sent",          -- 已发送
    DELETED = "deleted",    -- 已删除
}
```

**视图状态:**

```lua
ViewState = {
    MAILBOX = "mailbox",     -- 邮箱视图
    READER = "reader",       -- 阅读视图
    COMPOSE = "compose",     -- 编辑视图
    CONTACT = "contact",     -- 联系人视图
    SETTINGS = "settings",   -- 设置视图
}
```

---

## 七、命名规范

### 7.1 模块命名

| 类型     | 规范         | 示例                                    |
| ------ | ---------- | ------------------------------------- |
| 目录     | 全小写，下划线分隔  | `maildir/`, `folder_tree/`            |
| Lua 文件 | 全小写，下划线分隔  | `mail_item.lua`, `virtual_scroll.lua` |
| 模块名    | 全小写，下划线分隔  | `xyuan.storage.maildir`               |
| 类名     | PascalCase | `MailItem`, `FolderTree`              |
| 函数     | 全小写，下划线分隔  | `get_folder()`, `fetch_message()`     |
| 常量     | 全大写，下划线分隔  | `MAX_RETRY`, `DEFAULT_TIMEOUT`        |
| 私有变量   | 下划线前缀      | `_cache`, `_queue`                    |

### 7.2 路径规范

```lua
-- 绝对路径常量
XYUAN_ROOT      -- 项目根目录
XYUAN_DATA      -- 数据目录
XYUAN_CONFIG    -- 配置目录
XYUAN_CACHE     -- 缓存目录
XYUAN_LOG       -- 日志目录

-- 用户数据路径
XYUAN_HOME      -- ~/.xiyuan/
```

---

## 八、错误码定义

| 范围        | 类别   | 前缀      | 示例                                    |
| --------- | ---- | ------- | ------------------------------------- |
| 1000-1999 | 网络错误 | `NET_`  | `NET_CONNECT_FAILED`, `NET_TIMEOUT`   |
| 2000-2999 | 协议错误 | `PROT_` | `PROT_IMAP_BAD`, `PROT_SMTP_ERROR`    |
| 3000-3999 | 存储错误 | `STO_`  | `STO_READ_FAILED`, `STO_WRITE_ERROR`  |
| 4000-4999 | 认证错误 | `AUTH_` | `AUTH_FAILED`, `AUTH_TOKEN_EXPIRED`   |
| 5000-5999 | 配置错误 | `CFG_`  | `CFG_NOT_FOUND`, `CFG_INVALID`        |
| 9000-9999 | 系统错误 | `SYS_`  | `SYS_OUT_OF_MEMORY`, `SYS_PERMISSION` |

---

## 九、构建系统

### 9.1 CMakeLists.txt 结构

```cmake
cmake_minimum_required(VERSION 3.20)
project(xiyuan LANGUAGES C CXX)

# 查找依赖
find_package(PkgConfig REQUIRED)
pkg_check_modules(LUA51 REQUIRED lua5.1)
pkg_check_modules(OPENSSL REQUIRED openssl)
pkg_check_modules(SDL2 REQUIRED sdl2)

# 子目录
add_subdirectory(src/ext/c/socket)
add_subdirectory(src/ext/c/tls)
add_subdirectory(src/ext/cpp/thread)
```

### 9.2 Makefile 示例

```makefile
.PHONY: all clean build test install

LUA_VERSION = 5.5
PREFIX = /usr/local

all: build

build:
    @mkdir -p build
    @cd build && cmake .. && make -j$(nproc)

test:
    lua tests/run.lua

install:
    cd build && make install
    install -Dm755 bin/xiyuan $(PREFIX)/bin/xiyuan

clean:
    rm -rf build
```

---

## 十、开发计划

| 阶段          | 模块             | 优先级 | 预估工时 |
| ----------- | -------------- | --- | ---- |
| **Phase 1** | 核心层 (core)     | P0  | 2 周  |
| **Phase 2** | C 扩展层 (ext)    | P0  | 3 周  |
| **Phase 3** | 协议层 (protocol) | P0  | 2 周  |
| **Phase 4** | 存储层 (storage)  | P1  | 2 周  |
| **Phase 5** | 业务层 (service)  | P1  | 3 周  |
| **Phase 6** | TUI 界面         | P2  | 2 周  |
| **Phase 7** | Desktop GUI    | P2  | 4 周  |
| **Phase 8** | 测试与文档          | P1  | 2 周  |

**总计：约 20 周（约 5 个月）**

---

## 十一、技术选型汇总

| 组件         | 选型               | 原因           |
| ---------- | ---------------- | ------------ |
| **核心语言**   | Lua 5.5          | 轻量、快速、嵌入式    |
| **扩展语言**   | C/C++            | 高性能、底层控制     |
| **网络库**    | 自研 xy_socket     | 非阻塞 I/O、超时控制 |
| **TLS 库**  | OpenSSL 3.x      | 成熟、安全        |
| **线程库**    | 自研 xy_thread     | Lua 协程友好     |
| **JSON**   | 自研 xy_json       | 高性能、零拷贝      |
| **GUI 渲染** | SDL2 + OpenGL    | 跨平台、硬件加速     |
| **字体渲染**   | FreeType2        | 高质量、抗锯齿      |
| **存储**     | Maildir + SQLite | 简单、可靠        |
| **构建**     | CMake            | 跨平台、灵活       |

---

**确认这个方案后，我开始按模块逐步实现。**
用户希望看到完整的项目重写方案，包括所有模块和架构。我需要整理一个完整的、详细的方案，涵盖：

1. 项目整体架构
2. 目录结构
3. 核心模块设计
4. GUI 完整设计
5. C 扩展设计
6. 技术选型
7. 依赖关系
8. 文件清单

这是一个很大的方案，我需要完整地列出来。
那就列出整个方案吧
