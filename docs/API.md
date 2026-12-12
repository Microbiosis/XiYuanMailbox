# XiYuan Mailbox API 文档

> 最后核对：2026-12-12（依据：`rust/src/api/` 全部 20 个 `.rs` 的 `pub fn api_*` / `pub struct`、`rust/src/wasm/{imports,runtime,manifest,mod}.rs`、`flutter/lib/bridge/` 生成绑定、`rust/src/event_bus.rs`、`CHANGELOG.md` 未发布章节）
> 本文件是 Flutter Bridge API 与 WASM 插件 API 的**唯一正本**（登记见 [DOC_INVENTORY.md](./DOC_INVENTORY.md) §2）；其他文档只引用，不复制清单。架构与目录结构见 [ARCHITECTURE.md](./ARCHITECTURE.md)。

**版本**：V3.5.3 "Pearl"

---

## 目录

1. [Flutter Bridge API](#1-flutter-bridge-api)
2. [WASM 插件 API](#2-wasm-插件-api)
3. [错误代码与错误处理](#3-错误代码与错误处理)

---

## 1. Flutter Bridge API

Rust 宿主通过 `flutter_rust_bridge` 2.12.0 向 Flutter 暴露类型安全的 FFI 接口。全部桥接函数返回 `anyhow::Result<T>`，Dart 侧表现为 `Future<T>`（唯一例外见 §1.4）。

### 1.1 源码与绑定约定

| 层 | 位置 | 说明 |
|----|------|------|
| Rust 桥接层 | `rust/src/api/`（20 个 `.rs`） | `mod.rs` 为 FRB 扫描入口 + 薄包装；其余 19 个文件按域拆分 |
| Dart 生成绑定 | `flutter/lib/bridge/api/`（19 个 `.dart`） | 按域生成，文件名与 Rust 模块一一对应 |
| Dart 生成入口 | `flutter/lib/bridge/api.dart` | `crate::api` 路径（`mod.rs` 内直接定义的函数） |
| Dart 运行时 | `flutter/lib/bridge/frb_generated.dart`、`frb_generated.io.dart`、`lib.dart` | FRB 生成的 FFI 胶水层 |

**两条绑定路径**（FRB 按**函数定义处**的模块路径生成绑定，`pub use` 重新导出不产生新绑定）：

| 路径 | Rust 侧 | Dart 侧 | 覆盖范围 |
|------|---------|---------|---------|
| 模块路径 | `crate::api::<域>` | `flutter/lib/bridge/api/<域>.dart` | 各域模块内**未标注** `frb(ignore)` 的 `pub fn api_*` |
| crate 路径 | `crate::api` | `flutter/lib/bridge/api.dart` | `rust/src/api/mod.rs` 内**直接定义**的 `pub fn api_*`（69 个薄包装） |

同名函数在两条路径下都存在（如 `apiAccountSave` 既在 `api/account.dart` 也在 `api.dart`），函数名相同，靠 import 路径区分；`api.dart` 内的本地声明遮蔽被 import 的同名符号。Flutter 侧按需选择：`services/account_service.dart` 走模块路径，`pages/mail_detail.dart` 走 `api.dart`。

**函数总数**：Rust 侧 `rust/src/api/` 共 **170** 个 `pub fn api_*`（按域见 §1.3）。其中 7 个标注 `frb(ignore)` 不直接暴露，Dart 侧可见绑定共 **163** 个。

**遗留桥接层**：仓库另有 `flutter/rust/`（crate `xiyuan-flutter-bridge` v3.5.0，依赖 `xiyuan-core = { path = "../../rust" }`），是 FRB 早期布局留下的薄壳 crate，内含 20 个 `pub fn api_*`（含已从 `rust/src/api/` 删除的 `api_event_poll`）与一份已过期的 `frb_generated.rs`。`make flutter-dll` 仍会构建它，但当前 `flutter/lib/bridge/` 的绑定并非由它生成，Dart 侧也不调用 `apiEventPoll`（见 `flutter/lib/services/event_stream.dart` 注释）。本文件的清单以 `rust/src/api/` 为准。

### 1.2 数据模型

传输模型以 `rust/src/api/models.rs` 为准（`flutter/lib/bridge/api/models.dart` 为其 Dart 对应）。

```rust
// rust/src/api/models.rs
pub struct MailInfo {
    pub id: String,
    pub message_id: Option<String>,
    pub from: String,
    pub to: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body: Option<String>,
    pub body_html: Option<String>,   // HTML 正文（有 HTML 邮件时非空，供 WebView 渲染）
    pub body_text: Option<String>,   // 纯文本正文（始终可用，供 AI / 回复引用 / 搜索）
    pub date: Option<String>,
    pub is_read: bool,
    pub is_starred: bool,
    pub tags: Vec<String>,
    pub attachments: Vec<AttachmentInfo>,
    pub is_encrypted: bool,
    pub is_signed: bool,
}

pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: Option<String>,
}

pub struct AccountInfo {
    pub name: String,
    pub email: String,
    pub provider: String,
    pub connected: bool,
}

pub struct SearchResult {
    pub mails: Vec<MailInfo>,
    pub total: u64,          // 真实命中数，不再被 limit 截断
}

pub struct SendResult {
    pub success: bool,
    pub message: Option<String>,
}

pub struct ContactInfo {
    pub id: String,
    pub name: String,
    pub email: String,
    pub phone: Option<String>,
    pub group_name: Option<String>,
    pub avatar_url: Option<String>,
}
```

各域自有的传输模型（定义在对应域模块内）：

| 模型 | 字段 | 定义位置 |
|------|------|---------|
| `AccountListItem` | id, email, name, imap_host, imap_port: u16, smtp_host, smtp_port: u16, auth_type, is_active: bool | `rust/src/api/account.rs` |
| `ConnectionTestResult` | imap_ok: bool, smtp_ok: bool, imap_message, smtp_message | `rust/src/api/account.rs` |
| `AiBackendInfo` | endpoint, model, protocol, privacy_level, privacy_confirmed: bool | `rust/src/api/ai.rs` |
| `AiStatus` | backend_type, model, available: bool, privacy_level, privacy_confirmed: bool, privacy_warning: Option<String> | `rust/src/api/ai.rs` |
| `CleanupSuggestionInfo` | cleanup_type, count: usize, size_bytes: u64, description | `rust/src/api/cleanup.rs` |
| `CleanupPresetInfo` | name, description, max_age_days: Option<u32>, max_size_mb: Option<u64>, include_read: bool, include_unstarred: bool, target_folders: Vec<String> | `rust/src/api/cleanup.rs` |
| `CleanupAnalysisResult` | total_mails: usize, total_size_bytes: u64, suggestions: Vec<CleanupSuggestionInfo>, by_folder: HashMap<String, FolderStatsInfo> | `rust/src/api/cleanup.rs` |
| `FolderStatsInfo` | count: usize, size_bytes: u64, read_count: usize, starred_count: usize | `rust/src/api/cleanup.rs` |
| `E2EEKeyInfo` | fingerprint, user_id, algorithm, key_type, created_at: i64, expires_at: i64, is_active: bool | `rust/src/api/e2ee.rs` |
| `E2EEOperationResult` | success: bool, message: Option<String>, data: Option<String> | `rust/src/api/e2ee.rs` |
| `OfflineOpInfo` | id, op_type, params: HashMap<String,String>, priority: u8, status, retries: u32, max_retries: u32, created_at: i64 | `rust/src/api/offline.rs` |
| `PluginInspectResult` | name, id, version: Option<String>, permissions: Vec<String>, risk_level: u8, passed: bool, error: Option<String> | `rust/src/api/plugin_install.rs` |
| `PluginInstalledInfo` | id, name, version, description: Option<String>, author: Option<String>, permissions: Vec<String>, risk_level: u8, enabled: bool, has_actions: bool, path | `rust/src/api/plugin_lifecycle.rs` |
| `PluginActionInfo` | plugin_id, plugin_name, action_id, label, icon: Option<String>, location, confirm: bool, shortcut: Option<String> | `rust/src/api/plugin_actions.rs` |
| `RepoInfo` | owner, name, branch, enabled: bool, base_url | `rust/src/api/plugin_repo.rs` |
| `DiscoverablePluginInfo` | repo_owner, repo_name, plugin_id, name, version, description: Option<String>, author: Option<String>, permissions: Vec<String>, installed: bool, download_url, asset_size: u64, release_tag, prerelease: bool | `rust/src/api/plugin_repo.rs` |
| `PluginUpdateInfoResult` | plugin_id, current_version, latest_version, repo_owner, repo_name, download_url, release_tag | `rust/src/api/plugin_repo.rs` |
| `RuleInfo` | id, name, rule_type, status, priority: u8, logic, conditions: Vec<ConditionInfo>, actions: Vec<ActionInfo>, folders: Vec<String>, stop_on_match: bool, created_at: i64, enabled: bool | `rust/src/api/rule.rs` |
| `ConditionInfo` | field, operator, value, header: Option<String> | `rust/src/api/rule.rs` |
| `ActionInfo` | action_type, params: HashMap<String,String> | `rust/src/api/rule.rs` |
| `RuleExecuteResult` | matched_rule_ids: Vec<String>, actions_executed: Vec<ActionResult> | `rust/src/api/rule.rs` |
| `ActionResult` | action_type, success: bool | `rust/src/api/rule.rs` |

### 1.3 函数清单（按域）

下表列出每个域模块内**直接定义**的 `pub fn api_*`。Dart 侧函数名按 FRB 的驼峰转换给出；标注 `frb(ignore)` 的函数不生成绑定，仅能经 `mod.rs` 薄包装访问（见 §1.3.2）。

#### 1.3.1 域模块函数

**app — `rust/src/api/app.rs` → `flutter/lib/bridge/api/app.dart`（8 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_init() -> Result<String>` | `apiInit()` | 以当前目录为数据根初始化后端，返回 `"Pearl {版本}"` |
| `api_init_with_root(root_path: String) -> Result<String>` | `apiInitWithRoot({required String rootPath})` | 设置数据根 → 加载 `default.toml` → 注入 `ACTIVE_ACCOUNT` → 初始化存储 / Sentinel（共享 redb）/ 事件总线 |
| `api_set_active_account(account_json: String) -> Result<bool>` | `apiSetActiveAccount({required String accountJson})` | 覆盖写入 Rust 全局 `ACTIVE_ACCOUNT` |
| `api_data_root() -> Result<String>` | `apiDataRoot()` | 读取数据根路径 |
| `api_account_info() -> Result<AccountInfo>` | `apiAccountInfo()` | 从 `ACTIVE_ACCOUNT` 解析账户；未配置时返回 `provider = "none"`、`connected = false` |
| `api_health_check() -> Result<String>` | `apiHealthCheck()` | 固定返回 `"ok"` |
| `api_send_mail(to, subject, body, cc: Option<String>, encrypt: Option<bool>) -> Result<SendResult>` | `apiSendMail({required String to, required String subject, required String body, String? cc, bool? encrypt})` | 直连 `SmtpSession`；`encrypt = Some(true)` 时用 `api_e2ee_encrypt_mail` 加密正文（取首个收件人） |
| `api_download_attachment(mail_id, filename) -> Result<Vec<u8>>` | `apiDownloadAttachment({required String mailId, required String filename})` | 返回 JSON 字节：`{filename, mime_type, content_base64, size}` |

**events — `rust/src/api/events.rs` → `flutter/lib/bridge/api/events.dart`（2 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_event_stream(s: StreamSink<Vec<u8>>)` | `apiEventStream() -> Stream<Uint8List>` | 订阅事件总线；Sink 关闭即退出；广播 `Lagged` 时补发 `FullResync` |
| `api_event_publish(event_type, payload_json) -> Result<bool>` | `apiEventPublish({required String eventType, required String payloadJson})` | 事件类型白名单校验（17 种，见 `rust/src/event_bus.rs`）+ payload 必须是合法 JSON |

**idle — `rust/src/api/idle.rs` → `flutter/lib/bridge/api/idle.dart`（3 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_idle_start(folder: Option<String>) -> Result<bool>` | `apiIdleStart({String? folder})` | 从配置读 IMAP 连接信息启动后台 IDLE 线程；`folder` 缺省 `"INBOX"`；新邮件经事件总线发布 |
| `api_idle_stop() -> Result<bool>` | `apiIdleStop()` | 停止并清空 IDLE 监视器 |
| `api_idle_is_running() -> Result<bool>` | `apiIdleIsRunning()` | 查询监视器是否在运行 |

**models — `rust/src/api/models.rs` → `flutter/lib/bridge/api/models.dart`（0 个函数）**

仅承载 §1.2 的传输模型；另生成 `SearchResult.default_()`（Rust `Default` 实现）。

**storage — `rust/src/api/storage.rs` → `flutter/lib/bridge/api/storage.dart`（9 个，其中 7 个 `frb(ignore)`）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_storage_init() -> Result<bool>` | `apiStorageInit()` | **同步**（`frb(sync)`）；惰性初始化 redb + Tantivy，旧库自动改名为 `*.v340.bak` |
| `api_storage_search(text, folder, is_read, is_starred, has_attachments, limit, offset) -> Result<Vec<MailInfo>>` | `apiStorageSearch({...})` | 多条件搜索；`limit` 默认 50、`offset` 默认 0 |
| `api_storage_set_engine(store, searcher)` | — | `frb(ignore)`，Rust 内部（CLI / Flutter 共享）注入句柄 |
| `api_storage_toggle_read(mail_id) -> Result<bool>` | 经 `mod.rs`：`apiStorageToggleRead({required String mailId})` | `frb(ignore)`（模块路径）；置 `is_read = true` |
| `api_storage_toggle_star(mail_id) -> Result<bool>` | 经 `mod.rs`：`apiStorageToggleStar({required String mailId})` | `frb(ignore)`（模块路径）；置 `is_starred = true` |
| `api_storage_delete(mail_id) -> Result<bool>` | 经 `mod.rs`：`apiStorageDelete({required String mailId})` | `frb(ignore)`（模块路径） |
| `api_storage_fetch_mail(mail_id) -> Result<Option<MailInfo>>` | 经 `mod.rs`：`apiStorageFetchMail({required String mailId})` | `frb(ignore)`（模块路径）；`None` 表示不存在 |
| `api_storage_fetch_inbox(folder, limit: u32, offset: u32) -> Result<Vec<MailInfo>>` | 经 `mod.rs`：`apiStorageFetchInbox({required String folder, required int limit, required int offset})` | `frb(ignore)`（模块路径） |
| `api_storage_search_query(query) -> Result<SearchResult>` | 经 `mod.rs`：`apiStorageSearchQuery({required String query})` | `frb(ignore)`（模块路径）；IMAP 风格查询串，`total` 为真实命中数。语法：`is:read` / `is:unread` / `is:starred` / `has:attachment(s)` / `folder:` / `tag:` / `after:YYYY-MM-DD` / `before:YYYY-MM-DD`，其余文本作全文检索；`from:` / `to:` / `subject:` 前缀**不作为过滤条件**，会原样进入全文检索（见 `rust/src/storage/search.rs` 的 `parse_query_string`） |

**contact — `rust/src/api/contact.rs` → `flutter/lib/bridge/api/contact.dart`（4 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_contact_fetch_all() -> Result<Vec<ContactInfo>>` | `apiContactFetchAll()` | redb 持久化联系人列表 |
| `api_contact_add(name, email, phone: Option<String>, group_name: Option<String>) -> Result<ContactInfo>` | `apiContactAdd({required String name, required String email, String? phone, String? groupName})` | 新增联系人 |
| `api_contact_update(id, name: Option<String>, email: Option<String>, phone: Option<String>, group_name: Option<String>) -> Result<bool>` | `apiContactUpdate({required String id, String? name, String? email, String? phone, String? groupName})` | 更新联系人 |
| `api_contact_delete(id) -> Result<bool>` | `apiContactDelete({required String id})` | 删除联系人 |

**account — `rust/src/api/account.rs` → `flutter/lib/bridge/api/account.dart`（5 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_account_save(name, email, password, imap_host, imap_port: u16, smtp_host, smtp_port: u16, auth_type) -> Result<AccountListItem>` | `apiAccountSave({...})` | 写 redb + Vault 密码加密 + 写 `accounts.*` TOML + 置活跃账户 + 发 `AccountStateChanged` 事件 |
| `api_account_list() -> Result<Vec<AccountListItem>>` | `apiAccountList()` | 列出全部账户，按 `ACTIVE_ACCOUNT` 标记 `is_active` |
| `api_account_delete(id) -> Result<bool>` | `apiAccountDelete({required String id})` | 删除账户并清除 Vault 中的密码 |
| `api_account_test_connection(id) -> Result<ConnectionTestResult>` | `apiAccountTestConnection({required String id})` | 分别测试 IMAP / SMTP；密码只从 Vault 读取（Vault 未初始化直接报错） |
| `api_account_set_active(id) -> Result<bool>` | `apiAccountSetActive({required String id})` | 切换活跃账户并同步 TOML |

**ai — `rust/src/api/ai.rs` → `flutter/lib/bridge/api/ai.dart`（8 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_ai_setup(endpoint, api_key: Option<String>, model: Option<String>) -> Result<AiBackendInfo>` | `apiAiSetup({required String endpoint, String? apiKey, String? model})` | 自动探测协议 + 判定信任等级；`model` 默认 `"llama3"`；本地服务自动视为已确认隐私 |
| `api_ai_confirm_privacy() -> Result<bool>` | `apiAiConfirmPrivacy()` | 用户手动确认隐私风险 |
| `api_ai_status() -> Result<AiStatus>` | `apiAiStatus()` | 读取后端状态与隐私提示 |
| `api_ai_is_available() -> Result<bool>` | `apiAiIsAvailable()` | 是否已配置且已确认隐私 |
| `api_ai_chat(prompt, system_prompt: Option<String>, model: Option<String>) -> Result<String>` | `apiAiChat({required String prompt, String? systemPrompt, String? model})` | 通用对话请求 |
| `api_ai_summarize(text) -> Result<String>` | `apiAiSummarize({required String text})` | 中文邮件摘要（内置提示词） |
| `api_ai_translate(text, target_lang: Option<String>) -> Result<String>` | `apiAiTranslate({required String text, String? targetLang})` | 翻译，`target_lang` 默认 `"中文"` |
| `api_ai_reply_draft(original_email, tone: Option<String>) -> Result<String>` | `apiAiReplyDraft({required String originalEmail, String? tone})` | 生成回复草稿，`tone` 默认 `"专业礼貌"` |

**canvas — `rust/src/api/canvas.rs` → `flutter/lib/bridge/api/canvas.dart`（3 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_canvas_create(name, width: u32, height: u32) -> Result<u64>` | `apiCanvasCreate({required String name, required int width, required int height})` | 创建像素画布，返回句柄 id |
| `api_canvas_destroy(name) -> Result<()>` | `apiCanvasDestroy({required String name})` | 销毁画布；不存在时报错 |
| `api_canvas_flush(name) -> Result<()>` | `apiCanvasFlush({required String name})` | 将画布缓冲刷出 |

**cleanup — `rust/src/api/cleanup.rs` → `flutter/lib/bridge/api/cleanup.dart`（4 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_cleanup_presets() -> Result<Vec<CleanupPresetInfo>>` | `apiCleanupPresets()` | 列出内置清理预设 |
| `api_cleanup_analyze(preset_name) -> Result<CleanupAnalysisResult>` | `apiCleanupAnalyze({required String presetName})` | 分析存储并给出建议 |
| `api_cleanup_execute(preset_name) -> Result<u32>` | `apiCleanupExecute({required String presetName})` | 执行清理，返回删除条数 |
| `api_cleanup_estimate(preset_name) -> Result<u64>` | `apiCleanupEstimate({required String presetName})` | 估算可释放字节数 |

**e2ee — `rust/src/api/e2ee.rs` → `flutter/lib/bridge/api/e2ee.dart`（8 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_e2ee_generate_keypair(user_id, passphrase) -> Result<E2EEKeyInfo>` | `apiE2EeGenerateKeypair({required String userId, required String passphrase})` | 生成 RSA-4096 PGP 密钥对 |
| `api_e2ee_export_public_key(fingerprint) -> Result<String>` | `apiE2EeExportPublicKey({required String fingerprint})` | 导出 ASCII armored 公钥 |
| `api_e2ee_import_public_key(armored_key) -> Result<E2EEKeyInfo>` | `apiE2EeImportPublicKey({required String armoredKey})` | 导入公钥 |
| `api_e2ee_load_private_key(fingerprint, passphrase) -> Result<E2EEOperationResult>` | `apiE2EeLoadPrivateKey({required String fingerprint, required String passphrase})` | 解锁私钥 |
| `api_e2ee_list_keys() -> Result<Vec<E2EEKeyInfo>>` | `apiE2EeListKeys()` | 列出密钥 |
| `api_e2ee_delete_key(fingerprint) -> Result<E2EEOperationResult>` | `apiE2EeDeleteKey({required String fingerprint})` | 删除密钥 |
| `api_e2ee_encrypt_mail(plaintext, recipient_email) -> Result<String>` | `apiE2EeEncryptMail({required String plaintext, required String recipientEmail})` | 加密邮件正文 |
| `api_e2ee_decrypt_mail(ciphertext) -> Result<String>` | `apiE2EeDecryptMail({required String ciphertext})` | 解密邮件正文 |

**export — `rust/src/api/export.rs` → `flutter/lib/bridge/api/export.dart`（6 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_export_mails_csv(folder: Option<String>, limit: Option<u32>) -> Result<String>` | `apiExportMailsCsv({String? folder, int? limit})` | 导出邮件 CSV（`folder` 默认 `INBOX`，`limit` 默认 1000） |
| `api_export_mails_html(folder: Option<String>, limit: Option<u32>) -> Result<String>` | `apiExportMailsHtml({String? folder, int? limit})` | 导出邮件 HTML |
| `api_export_mails_json(folder: Option<String>, limit: Option<u32>) -> Result<String>` | `apiExportMailsJson({String? folder, int? limit})` | 导出邮件 JSON |
| `api_export_contacts_vcf() -> Result<String>` | `apiExportContactsVcf()` | 导出联系人 vCard |
| `api_export_contacts_csv() -> Result<String>` | `apiExportContactsCsv()` | 导出联系人 CSV |
| `api_export_contacts_json() -> Result<String>` | `apiExportContactsJson()` | 导出联系人 JSON |

**offline — `rust/src/api/offline.rs` → `flutter/lib/bridge/api/offline.dart`（6 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_offline_enqueue(op_type, params: HashMap<String,String>, priority: Option<u8>) -> Result<bool>` | `apiOfflineEnqueue({required String opType, required Map<String,String> params, int? priority})` | 入队离线操作 |
| `api_offline_list() -> Result<Vec<OfflineOpInfo>>` | `apiOfflineList()` | 列出队列 |
| `api_offline_size() -> Result<u32>` | `apiOfflineSize()` | 队列长度 |
| `api_offline_clear() -> Result<bool>` | `apiOfflineClear()` | 清空队列 |
| `api_offline_set_network(status) -> Result<bool>` | `apiOfflineSetNetwork({required String status})` | 设置网络状态 |
| `api_offline_replay() -> Result<u32>` | `apiOfflineReplay()` | 手动触发重放，返回成功条数 |

出队顺序为 `priority` **降序**（数值越大越先执行），队列结构为 `VecDeque`（见 [CHANGELOG.md](../CHANGELOG.md) 未发布章节）。

**rule — `rust/src/api/rule.rs` → `flutter/lib/bridge/api/rule.dart`（12 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_rule_add(rule: RuleInfo) -> Result<String>` | `apiRuleAdd({required RuleInfo ruleInfo})` | 新增规则，返回规则 id |
| `api_rule_get(id) -> Result<Option<RuleInfo>>` | `apiRuleGet({required String id})` | 读取规则 |
| `api_rule_list() -> Result<Vec<String>>` | `apiRuleList()` | 列出规则 id |
| `api_rule_delete(id) -> Result<bool>` | `apiRuleDelete({required String id})` | 删除规则 |
| `api_rule_update(id, patch: HashMap<String,String>) -> Result<bool>` | `apiRuleUpdate({required String id, required Map<String,String> patch})` | 局部更新 |
| `api_rule_set_enabled(id, enabled: bool) -> Result<bool>` | `apiRuleSetEnabled({required String id, required bool enabled})` | 启用 / 停用 |
| `api_rule_duplicate(id, new_name: Option<String>) -> Result<Option<String>>` | `apiRuleDuplicate({required String id, String? newName})` | 复制规则，返回新 id |
| `api_rule_execute(fields: HashMap<String,String>, folder: Option<String>, mode: Option<String>, mail_id) -> Result<RuleExecuteResult>` | `apiRuleExecute({required Map<String,String> fields, String? folder, String? mode, required String mailId})` | 匹配 + 执行 |
| `api_rule_stats() -> Result<HashMap<String,u32>>` | `apiRuleStats()` | 规则统计 |
| `api_rule_export() -> Result<String>` | `apiRuleExport()` | 导出规则 JSON |
| `api_rule_import(json) -> Result<u32>` | `apiRuleImport({required String json})` | 导入规则 JSON，返回导入条数 |
| `api_rule_clear() -> Result<bool>` | `apiRuleClear()` | 清空规则 |

**template — `rust/src/api/template.rs` → `flutter/lib/bridge/api/template.dart`（2 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_template_render(template, context_json, partials_json: Option<String>) -> Result<String>` | `apiTemplateRender({required String template, required String contextJson, String? partialsJson})` | 渲染 Mustache-like 模板（`{{var}}` / `{{{raw}}}` / `{{#if}}` / `{{#each}}` / `{{>partial}}` / `{{!-- comment --}}`） |
| `api_template_validate(template) -> Result<bool>` | `apiTemplateValidate({required String template})` | 校验模板语法，不产出内容 |

**plugin_install — `rust/src/api/plugin_install.rs` → `flutter/lib/bridge/api/plugin_install.dart`（6 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_plugin_inspect(source_code) -> Result<PluginInspectResult>` | `apiPluginInspect({required String sourceCode})` | 解析 `plugin.toml` 内容并评估风险，不执行代码 |
| `api_plugin_install(source_code) -> Result<PluginInspectResult>` | `apiPluginInstall({required String sourceCode})` | 从 TOML 内容安装；`.wasm` 须已在 `plugins/<id>/` |
| `api_plugin_install_from_path(path) -> Result<PluginInspectResult>` | `apiPluginInstallFromPath({required String path})` | 从本地目录或 `.zip` 安装 |
| `api_plugin_install_from_url(url) -> Result<PluginInspectResult>` | `apiPluginInstallFromUrl({required String url})` | 从 HTTP URL 安装（`.zip` 或 `.toml`） |
| `api_plugin_install_from_dir(dir_path) -> Result<PluginInspectResult>` | `apiPluginInstallFromDir({required String dirPath})` | 向后兼容包装 → `api_plugin_install_from_path` |
| `api_plugin_install_from_archive(archive_path) -> Result<PluginInspectResult>` | `apiPluginInstallFromArchive({required String archivePath})` | 向后兼容包装 → `api_plugin_install_from_path` |

所有安装路径最终汇聚到同一条核心管线：解析清单 → 校验 ID → 定位 `.wasm` → 原子落盘到 `plugins/<id>/` → 加载运行时。ZIP 解压有条目数（2048）、单条目（64 MB）、总大小（100 MB）上限，并拒绝路径穿越、绝对路径与符号链接条目。

**plugin_lifecycle — `rust/src/api/plugin_lifecycle.rs` → `flutter/lib/bridge/api/plugin_lifecycle.dart`（4 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_plugin_list() -> Result<Vec<PluginInstalledInfo>>` | `apiPluginList()` | 扫描插件目录并读取 `plugin.toml` |
| `api_plugin_uninstall(plugin_id) -> Result<bool>` | `apiPluginUninstall({required String pluginId})` | 从运行时卸载并删除插件目录 |
| `api_plugin_enable(plugin_id) -> Result<bool>` | `apiPluginEnable({required String pluginId})` | 移出禁用集合并尝试加载到运行时 |
| `api_plugin_disable(plugin_id) -> Result<bool>` | `apiPluginDisable({required String pluginId})` | 加入禁用集合（`config/disabled_plugins.json`）并从运行时卸载 |

**plugin_actions — `rust/src/api/plugin_actions.rs` → `flutter/lib/bridge/api/plugin_actions.dart`（2 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_plugin_actions(location) -> Result<Vec<PluginActionInfo>>` | `apiPluginActions({required String location})` | 取指定位置的功能键；`location` 取 `"mail_detail"` / `"compose"` / `"toolbar"` |
| `api_plugin_call_action(plugin_id, action_id, context_json) -> Result<bool>` | `apiPluginCallAction({required String pluginId, required String actionId, required String contextJson})` | 五层安全链：ID 格式校验 → 插件已启用 → 清单中存在该功能键 → JSON 大小 / 合法性校验 → 审计日志 |

**plugin_repo — `rust/src/api/plugin_repo.rs` → `flutter/lib/bridge/api/plugin_repo.dart`（9 个）**

| Rust | Dart | 说明 |
|------|------|------|
| `api_plugin_repo_list() -> Result<Vec<RepoInfo>>` | `apiPluginRepoList()` | 列出已配置仓库 |
| `api_plugin_repo_add(owner, name, branch: Option<String>, base_url: Option<String>) -> Result<bool>` | `apiPluginRepoAdd({required String owner, required String name, String? branch, String? baseUrl})` | 添加仓库；`branch` 默认 `"main"`，`base_url` 默认 `"https://api.github.com"` |
| `api_plugin_repo_add_from_url(url) -> Result<bool>` | `apiPluginRepoAddFromUrl({required String url})` | 从 URL 解析并添加 |
| `api_plugin_repo_remove(owner, name) -> Result<bool>` | `apiPluginRepoRemove({required String owner, required String name})` | 移除仓库 |
| `api_plugin_repo_toggle(owner, name, enabled: bool) -> Result<bool>` | `apiPluginRepoToggle({required String owner, required String name, required bool enabled})` | 切换仓库启用状态 |
| `api_plugin_discover() -> Result<Vec<DiscoverablePluginInfo>>` | `apiPluginDiscover()` | 发现各仓库可用插件 |
| `api_plugin_install_from_repo(owner, name, plugin_id, download_url, release_tag) -> Result<bool>` | `apiPluginInstallFromRepo({...})` | 从 GitHub Release 安装并加载运行时 |
| `api_plugin_check_updates() -> Result<Vec<PluginUpdateInfoResult>>` | `apiPluginCheckUpdates()` | 版本比对更新检测 |
| `api_plugin_update(plugin_id, download_url, release_tag) -> Result<bool>` | `apiPluginUpdate({...})` | 重新下载 Release 资产并更新 |

#### 1.3.2 `mod.rs` 薄包装与兼容层（69 个）

`rust/src/api/mod.rs` 在域模块之外**直接定义**了 69 个 `pub fn api_*`，全部委托到对应域模块（FRB 的 `crate::api` 路径入口）。绑定落在 `flutter/lib/bridge/api.dart`。

| 分区 | Rust（`mod.rs`） | Dart（`api.dart`） |
|------|-------------------|-------------------|
| 联系人（4） | `api_fetch_contacts` / `api_add_contact` / `api_update_contact` / `api_delete_contact` | `apiFetchContacts` / `apiAddContact` / `apiUpdateContact` / `apiDeleteContact` |
| 存储直通轨（8） | `api_storage_init` / `api_storage_search` / `api_storage_toggle_read` / `api_storage_toggle_star` / `api_storage_delete` / `api_storage_fetch_mail` / `api_storage_fetch_inbox` / `api_storage_search_query` | `apiStorageInit` / `apiStorageSearch` / `apiStorageToggleRead` / `apiStorageToggleStar` / `apiStorageDelete` / `apiStorageFetchMail` / `apiStorageFetchInbox` / `apiStorageSearchQuery` |
| 兼容旧名（6） | `api_fetch_inbox` / `api_fetch_mail` / `api_delete_mail` / `api_search_mails` / `api_toggle_star` / `api_toggle_read` | `apiFetchInbox` / `apiFetchMail` / `apiDeleteMail` / `apiSearchMails` / `apiToggleStar` / `apiToggleRead` |
| 账户（5） | `api_account_save` / `api_account_list` / `api_account_delete` / `api_account_test_connection` / `api_account_set_active` | `apiAccountSave` / `apiAccountList` / `apiAccountDelete` / `apiAccountTestConnection` / `apiAccountSetActive` |
| E2EE（8） | `api_e2ee_generate_keypair` / `api_e2ee_export_public_key` / `api_e2ee_import_public_key` / `api_e2ee_load_private_key` / `api_e2ee_list_keys` / `api_e2ee_delete_key` / `api_e2ee_encrypt_mail` / `api_e2ee_decrypt_mail` | `apiE2EeGenerateKeypair` / `apiE2EeExportPublicKey` / `apiE2EeImportPublicKey` / `apiE2EeLoadPrivateKey` / `apiE2EeListKeys` / `apiE2EeDeleteKey` / `apiE2EeEncryptMail` / `apiE2EeDecryptMail` |
| 离线队列（6） | `api_offline_enqueue` / `api_offline_list` / `api_offline_size` / `api_offline_clear` / `api_offline_set_network` / `api_offline_replay` | `apiOfflineEnqueue` / `apiOfflineList` / `apiOfflineSize` / `apiOfflineClear` / `apiOfflineSetNetwork` / `apiOfflineReplay` |
| 规则（12） | `api_rule_add` / `api_rule_get` / `api_rule_list` / `api_rule_delete` / `api_rule_update` / `api_rule_set_enabled` / `api_rule_duplicate` / `api_rule_execute` / `api_rule_stats` / `api_rule_export` / `api_rule_import` / `api_rule_clear` | `apiRuleAdd` / `apiRuleGet` / `apiRuleList` / `apiRuleDelete` / `apiRuleUpdate` / `apiRuleSetEnabled` / `apiRuleDuplicate` / `apiRuleExecute` / `apiRuleStats` / `apiRuleExport` / `apiRuleImport` / `apiRuleClear` |
| 数据导出（6） | `api_export_mails_csv` / `api_export_mails_html` / `api_export_mails_json` / `api_export_contacts_vcf` / `api_export_contacts_csv` / `api_export_contacts_json` | `apiExportMailsCsv` / `apiExportMailsHtml` / `apiExportMailsJson` / `apiExportContactsVcf` / `apiExportContactsCsv` / `apiExportContactsJson` |
| 清理向导（4） | `api_cleanup_presets` / `api_cleanup_analyze` / `api_cleanup_execute` / `api_cleanup_estimate` | `apiCleanupPresets` / `apiCleanupAnalyze` / `apiCleanupExecute` / `apiCleanupEstimate` |
| AI（8） | `api_ai_setup` / `api_ai_confirm_privacy` / `api_ai_status` / `api_ai_is_available` / `api_ai_chat` / `api_ai_summarize` / `api_ai_translate` / `api_ai_reply_draft` | `apiAiSetup` / `apiAiConfirmPrivacy` / `apiAiStatus` / `apiAiIsAvailable` / `apiAiChat` / `apiAiSummarize` / `apiAiTranslate` / `apiAiReplyDraft` |
| AI 向后兼容（2） | `api_ai_setup_ollama` / `api_ai_setup_openai` | `apiAiSetupOllama` / `apiAiSetupOpenai` |

兼容层 6 个旧名函数与存储直通轨行为一致，唯一差异是返回类型：`api_fetch_mail` 返回 `MailInfo`（不存在时返回错误），而 `api_storage_fetch_mail` 返回 `Option<MailInfo>`。

### 1.4 同步 / 异步约定

- **Dart 侧一律 `await`**：除 `apiStorageInit()` 外的所有桥接函数在 Dart 侧返回 `Future`，调用方需 `await`。
- **唯一的同步函数**：`api_storage_init` 保留 `#[cfg_attr(feature = "flutter", frb(sync))]`（`rust/src/api/mod.rs` 与 `rust/src/api/storage.rs` 各一处），Dart 侧签名为 `bool apiStorageInit()`。
- **存储 API 异步化**：`api_storage_toggle_read` / `api_storage_toggle_star` / `api_storage_delete` / `api_storage_fetch_mail` / `api_storage_fetch_inbox` / `api_storage_search_query` 已去掉 `frb(sync)`，Dart 侧改为 `await`（见 [CHANGELOG.md](../CHANGELOG.md) 未发布章节「存储 API 异步化」）。Dart 侧证据：`flutter/lib/bridge/api/storage.dart` 中 `apiStorageInit` 返回 `bool`、`apiStorageSearch` 返回 `Future<List<MailInfo>>`；`flutter/lib/bridge/api.dart` 中 `apiStorageToggleRead` 等返回 `Future<bool>`。
- **事件流**：`api_event_stream` 不是 `Future` 而是 `Stream<Uint8List>`，用 `apiEventStream().listen(...)` 消费；Flutter 侧见 `flutter/lib/services/event_stream.dart`。

---

## 2. WASM 插件 API

WASM 插件通过 `wasmtime` 运行时在沙箱中执行，插件通过 `env` 命名空间导入主机函数。

**源码**：`rust/src/wasm/imports.rs`（主机函数）、`rust/src/wasm/runtime.rs`（运行时与沙箱）、`rust/src/wasm/manifest.rs`（清单解析）、`rust/src/wasm/mod.rs`（运行时单例与目录扫描）。

### 2.1 运行时与沙箱

| 项 | 值 | 位置 |
|----|----|------|
| 引擎 | wasmtime 全局单例，启用燃料计量 + Epoch 中断 | `rust/src/wasm/runtime.rs` |
| 每次顶层调用燃料上限 | `fuel_limit = 100_000_000` | `runtime.rs`（`PluginState.fuel_limit`） |
| 初始化阶段燃料上限 | `set_fuel(10_000_000)` | `runtime.rs`（`load_plugin`） |
| 线性内存上限 | 16 MB | `runtime.rs`（`MemoryLimit.max_bytes`） |
| 表增长上限 | 10 000 项 | `runtime.rs`（`table_growing`） |
| 主机操作累计超时 | 2000 ms（每次顶层调用重置） | `imports.rs`（`HOST_OP_TIMEOUT_MS`） |
| 插件 ID 规则 | 反向域名格式（至少 3 段，段内仅 `[A-Za-z0-9-_]`） | `manifest.rs`（`validate_plugin_id`） |
| 插件导出函数签名 | 统一 `(ctx_ptr: i32, ctx_len: i32) -> i32` | `manifest.rs`（`ActionDecl.func`）、`runtime.rs`（`call_plugin_func`） |

### 2.2 内存与数据交换约定

- 插件 **必须** 导出名为 `memory` 的 WebAssembly 线性内存，否则主机函数读写时返回 `"插件未导出 memory"`。
- 主机与插件之间用**指针 (i32) + 长度 (i32)** 传递数据。
- 读操作带越界检查（`read_string` / `read_bytes`），越界返回 `"内存越界: 读取 [start..end]，实际大小 N"`。
- 写操作必须传入 `out_capacity`；`write_bytes_safe` 双层校验（线性内存边界 + 容量）。
- **写入返回值约定**：`> 0` 为实际写入字节数；`< 0` 表示缓冲区不足，`|返回值|` 为所需容量（调用方据此扩容重试）；`0` 表示失败或键不存在。

### 2.3 主机函数清单（5 组 10 个）

| 组 | 函数 | 签名 | 权限要求 | 说明 |
|----|------|------|---------|------|
| 日志 | `plugin_log` | `(msg_ptr: i32, msg_len: i32)` | 无 | 写一条 info 级日志（`[WASM plugin] {msg}`） |
| 配置 | `config_get` | `(key_ptr: i32, key_len: i32, out_ptr: i32, out_capacity: i32) -> i32` | 无 | 读取配置值；键不存在返回 0；容量不足返回负值 |
| 配置 | `config_set` | `(key_ptr: i32, key_len: i32, val_ptr: i32, val_len: i32)` | 无 | 写入配置值（写入插件自身命名空间） |
| 事件 | `event_emit` | `(type_ptr: i32, type_len: i32, payload_ptr: i32, payload_len: i32)` | **`notification`** | 向事件总线发布事件；事件类型须在白名单内，负载解析失败降级为 `Null` |
| 邮件 | `mail_list` | `(folder_ptr: i32, folder_len: i32, limit: i32, offset: i32, out_ptr: i32, out_capacity: i32) -> i32` | **`mail.read`** | 按文件夹取邮件列表（JSON 数组）；超时返回 `-1` |
| 邮件 | `mail_get` | `(id_ptr: i32, id_len: i32, out_ptr: i32, out_capacity: i32) -> i32` | **`mail.read`** | 取单封邮件（JSON 对象）；未找到或出错返回 0 |
| 邮件 | `mail_search` | `(query_ptr: i32, query_len: i32, out_ptr: i32, out_capacity: i32) -> i32` | **`mail.read`** | IMAP 风格查询串搜索（JSON 对象）；超时返回 `-1` |
| 工具 | `util_hash_sha256` | `(data_ptr: i32, data_len: i32, out_ptr: i32)` | 无 | 写 32 字节 SHA-256 摘要；输出区不足 32 字节则静默跳过 |
| 工具 | `util_now_ms` | `() -> i64` | 无 | Unix epoch 毫秒时间戳 |
| 工具 | `util_log` | `(level: i32, msg_ptr: i32, msg_len: i32)` | 无 | 分级日志：0 = error、1 = warn、2 = info、其余 = debug |

### 2.4 权限模型

- 插件在 `plugin.toml` 的 `[[permissions]]` 中声明权限，加载时写入 `PluginState.granted_permissions`。
- **零信任**：`granted_permissions` 为空时，一切需要权限的主机操作一律拒绝（消息含「未声明任何权限，拒绝 …（零信任模式）」）；声明了但不含所需权限则拒绝（消息含「缺少权限 '…'，拒绝执行」）。
- **内部键过滤**：以 `__` **开头且以 `__` 结尾**的键（如 `__action_context__`）为宿主内部使用，`config_get` / `config_set` 均拒绝。
- 权限词表与危险等级（`manifest.rs` 的 `PluginPermission`）：

| 权限名 | 危险等级 | 主机函数层是否校验 |
|--------|---------|-------------------|
| `network` | 3 | 否（仅参与风险评分） |
| `mail.read` | 2 | **是**（`mail_list` / `mail_get` / `mail_search`） |
| `mail.write` | 2 | 否 |
| `mail.send` | 3 | 否 |
| `vault.read` | 3 | 否 |
| `vault.write` | 4 | 否 |
| `file.read` | 2 | 否 |
| `file.write` | 2 | 否 |
| `notification` | 1 | **是**（`event_emit`） |
| `bayes.classify` | 1 | 否 |
| `bayes.train` | 1 | 否 |

### 2.5 清单格式（`plugin.toml`）

```toml
[plugin]
id = "com.github.username.my_plugin"   # 必填，反向域名格式
name = "我的插件"                        # 必填
version = "1.0.0"                        # 必填
description = "插件描述"                  # 可选
author = "作者名"                        # 可选
url = "https://…"                        # 可选

[entry]
wasm = "plugin.wasm"                     # 可选，默认 "plugin.wasm"

[[permissions]]
name = "mail.read"

[[dependencies]]
id = "com.github.other.lib"
version = ">=1.0.0"

[[actions]]                              # 插件功能键
id = "translate"
label = "翻译"
icon = "languages"                       # 可选，Lucide 图标名
location = "mail_detail"                 # mail_detail / compose / toolbar，默认 mail_detail
func = "translate_action"                # 导出的 WASM 函数名
confirm = false                          # 可选
shortcut = "Ctrl+Shift+T"                # 可选
```

- 解析入口：`manifest.rs` 的 `parse_manifest` / `parse_manifest_file`。
- 风险评分：`risk_assessment` 输出 0–10 分；ID 为空 +3，ID 不合法 +5，再累加各权限危险等级，上限 10。
- `[entry] lua` 字段为 Lua 时代遗留，解析后不被使用（Lua 运行时已移除）。

### 2.6 功能键（`ActionDecl`）

插件通过 `[[actions]]` 声明按钮位置与行为，宿主侧读取接口为 `api_plugin_actions`（按位置取列表）与 `api_plugin_call_action`（执行）。

`api_plugin_call_action` 的五层安全链：① `plugin_id` 反向域名格式校验 → ② 插件未处于禁用集合 → ③ `action_id` 存在于清单 → ④ `context_json` 大小与 JSON 合法性校验 → ⑤ 写审计日志。

---

## 3. 错误代码与错误处理

### 3.1 错误模型

所有桥接函数在 Rust 侧返回 `anyhow::Result<T>`。FRB 将其映射为 Dart 侧抛出 `AnyhowException`（来自 `flutter_rust_bridge_for_generated.dart`），异常消息即 Rust 侧 `anyhow::anyhow!("…")` 的中文原文。生成代码见 `flutter/lib/bridge/frb_generated.dart`（`dco_decode_AnyhowException` / `sse_decode_AnyhowException`）。

**没有稳定错误码**：错误以自由文本消息传递，仓库中不存在错误码枚举或常量表。

### 3.2 关于旧版错误代码表

旧版本文档列出的 `E_CONFIG_INVALID` / `E_CONNECT_FAILED` / `E_AUTH_FAILED` / `E_NOT_FOUND` / `E_PERMISSION_DENIED` / `E_TIMEOUT` / `E_VALIDATION_FAILED` **在仓库源码中不存在**——全仓库检索仅命中旧版 `docs/API.md` 自身。该表已删除；请勿在代码或文档中引用这些代码。

### 3.3 用返回字段表达失败

部分接口不抛异常，而是用返回结构体中的标志字段表达失败：

| 接口 | 失败表达 |
|------|---------|
| `api_send_mail` | `SendResult.success = false`，`message` 给出原因（如 `"SMTP 未配置，请在设置中配置发件服务器"`、`"SMTP 连接失败: …"`、`"发送失败: …"`） |
| `api_account_test_connection` | `ConnectionTestResult.imap_ok` / `smtp_ok` + 各自的 `*_message` |
| `api_e2ee_load_private_key` / `api_e2ee_delete_key` | `E2EEOperationResult.success` + `message` / `data` |
| `api_plugin_inspect` | `PluginInspectResult.passed` + `error` |
| `api_ai_status` | `AiStatus.available` + `privacy_warning` |

### 3.4 常见失败原因

| 消息片段 | 触发条件 | 位置 |
|---------|---------|------|
| `存储引擎未初始化` | 存储引擎未成功初始化 | `rust/src/api/storage.rs` |
| `邮件不存在` | 按 id 取信但邮件缺失 | `rust/src/api/mod.rs`、`rust/src/api/app.rs` |
| `附件 '…' 不存在` / `附件内容为空（旧数据未存储二进制内容）` | 附件匹配或内容为空 | `rust/src/api/app.rs` |
| `账户不存在: …` | 账户 id 无效 | `rust/src/api/account.rs` |
| `Vault 未初始化，请先设置主密码` | 未设置主密码 | `rust/src/api/e2ee.rs`、`rust/src/api/account.rs` |
| `SMTP 未配置，请在设置中配置发件服务器` | 未配置 SMTP | `rust/src/api/app.rs`（经 `SendResult.message` 返回） |
| `IMAP 未配置，无法启动 IDLE` | 未配置 IMAP | `rust/src/api/idle.rs` |
| `未知事件类型: …` | 事件类型不在 17 种白名单内 | `rust/src/api/events.rs` |
| `payload_json 不是有效 JSON: …` | 事件负载非法 | `rust/src/api/events.rs` |
| `插件 ID 无效: …` / `无效的插件 ID: …` | 插件 ID 不符合反向域名格式 | `rust/src/api/plugin_install.rs`、`rust/src/api/plugin_actions.rs` |
| `插件 … 已禁用` / `插件 … 未找到` | 插件被禁用或不存在 | `rust/src/api/plugin_actions.rs`、`rust/src/api/plugin_lifecycle.rs` |
| `清单解析失败: …` / `目录内未找到 plugin.toml` | 清单缺失或非法 | `rust/src/api/plugin_install.rs` |
| `运行时锁中毒: …` | WASM 运行时读写锁毒化 | `rust/src/api/plugin_*.rs` |
| `画板不存在: …` | 画布句柄无效 | `rust/src/api/canvas.rs` |
| `AI 未配置` | 尚未配置 AI 后端 | `rust/src/api/ai.rs` |
| `插件执行超限 (Fuel 耗尽)` / `插件执行超时 (Epoch 中断)` | WASM 执行超限 | `rust/src/wasm/runtime.rs` |
| `插件 … 未声明任何权限，拒绝 …（零信任模式）` / `插件 … 缺少权限 '…'，拒绝执行` | 权限校验失败 | `rust/src/wasm/imports.rs` |
| `插件未导出 memory` / `内存越界: 读取 […]` | 线性内存访问失败 | `rust/src/wasm/imports.rs` |

### 3.5 需复核

以下为核对代码后仍无法判定、标记为**需复核**的疑点（未在代码中确认，不作为正本结论）：

1. **权限落地范围**：`PluginPermission` 定义了 11 种权限，但主机函数层只有 `mail.read` 与 `notification` 两类被实际校验（`rust/src/wasm/imports.rs` 中 `check_permission` 的 4 处调用点）。其余权限仅参与风险评分，是否应补齐对应主机函数需确认。
2. **`api_ai_setup_ollama` / `api_ai_setup_openai`**：源码注释写「向后兼容包装（frb_generated.rs 旧版引用，codegen 后删除）」，但二者当前仍生成 Dart 绑定（`flutter/lib/bridge/api.dart`），是否保留需确认。
3. **`api_storage_search` 的双重绑定**：`storage.rs` 中其余 7 个存储函数都标了 `frb(ignore)`，唯独 `api_storage_search` 未标，导致它在模块路径与 `crate::api` 路径各有一份绑定。是否属遗漏需确认。
4. **`[entry] lua` 字段**：`EntryConfig` 仍保留 `lua: Option<String>`，但 Lua 运行时已移除、该字段解析后不被使用。是否保留待确认。
5. **遗留桥接 crate `flutter/rust/`**：`xiyuan-flutter-bridge` v3.5.0 仍保留 `api_event_poll` 等 20 个旧函数，且 `make flutter-dll` 仍会构建它，但其 Dart 绑定已被 `flutter/lib/bridge/` 取代。该 crate 应移除、归档还是与 `rust/src/api/` 合并，需确认。

---

## 许可

本 API 文档随仓库采用 AGPLv3 许可（见 [README.md](../README.md) 许可证章节）。
