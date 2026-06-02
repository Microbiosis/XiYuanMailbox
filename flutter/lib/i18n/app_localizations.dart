/// XiYuan App 本地化系统
/// 替代 Lua XiYuanI18n.lua (1146行) + XiYuanLocale.lua (894行)
///
/// 支持 11 种语言: zh_CN, zh_TW, en_US, en_GB, ja_JP, ko_KR, de_DE, fr_FR, es_ES, ru_RU, pt_BR
library;

import 'package:flutter/material.dart';

/// 支持的语言列表
const supportedLocales = [
  Locale('zh', 'CN'),
  Locale('zh', 'TW'),
  Locale('en', 'US'),
  Locale('en', 'GB'),
  Locale('ja'),
  Locale('ko'),
  Locale('de'),
  Locale('fr'),
  Locale('es'),
  Locale('ru'),
  Locale('pt', 'BR'),
];

/// 语言代码 → 显示名称映射
const languageNames = {
  'zh_CN': '简体中文',
  'zh_TW': '繁體中文',
  'en_US': 'English (US)',
  'en_GB': 'English (UK)',
  'ja_JP': '日本語',
  'ko_KR': '한국어',
  'de_DE': 'Deutsch',
  'fr_FR': 'Français',
  'es_ES': 'Español',
  'ru_RU': 'Русский',
  'pt_BR': 'Português (BR)',
};

/// 翻译字符串存储
class _Strings {
  final String appName;
  final String appDescription;
  final String buttonOk;
  final String buttonCancel;
  final String buttonSave;
  final String buttonDelete;
  final String buttonEdit;
  final String buttonSend;
  final String buttonReply;
  final String buttonForward;
  final String buttonCompose;
  final String folderInbox;
  final String folderSent;
  final String folderDrafts;
  final String folderTrash;
  final String folderSpam;
  final String folderArchive;
  final String statusSending;
  final String statusSent;
  final String statusFailed;
  final String statusLoading;
  final String statusSaved;
  final String statusComposing;
  final String errorNetwork;
  final String errorTimeout;
  final String errorAuth;
  final String errorServer;
  final String errorUnknown;
  final String timeJustNow;
  final String Function(int n) timeMinutesAgo;
  final String Function(int n) timeHoursAgo;
  final String Function(int n) timeDaysAgo;
  final String Function(int n) timeMonthsAgo;
  final String Function(int n) timeYearsAgo;
  final String Function(int n) mailCount;
  final String Function(int n) unreadCount;

  const _Strings({
    required this.appName,
    required this.appDescription,
    required this.buttonOk,
    required this.buttonCancel,
    required this.buttonSave,
    required this.buttonDelete,
    required this.buttonEdit,
    required this.buttonSend,
    required this.buttonReply,
    required this.buttonForward,
    required this.buttonCompose,
    required this.folderInbox,
    required this.folderSent,
    required this.folderDrafts,
    required this.folderTrash,
    required this.folderSpam,
    required this.folderArchive,
    required this.statusSending,
    required this.statusSent,
    required this.statusFailed,
    required this.statusLoading,
    required this.statusSaved,
    required this.statusComposing,
    required this.errorNetwork,
    required this.errorTimeout,
    required this.errorAuth,
    required this.errorServer,
    required this.errorUnknown,
    required this.timeJustNow,
    required this.timeMinutesAgo,
    required this.timeHoursAgo,
    required this.timeDaysAgo,
    required this.timeMonthsAgo,
    required this.timeYearsAgo,
    required this.mailCount,
    required this.unreadCount,
  });
}

/// 简体中文
const _zhCN = _Strings(
  appName: '汐源邮箱',
  appDescription: '潮汐之源，连接无限',
  buttonOk: '确定',
  buttonCancel: '取消',
  buttonSave: '保存',
  buttonDelete: '删除',
  buttonEdit: '编辑',
  buttonSend: '发送',
  buttonReply: '回复',
  buttonForward: '转发',
  buttonCompose: '撰写',
  folderInbox: '收件箱',
  folderSent: '已发送',
  folderDrafts: '草稿箱',
  folderTrash: '垃圾箱',
  folderSpam: '垃圾邮件',
  folderArchive: '归档',
  statusSending: '发送中...',
  statusSent: '已发送',
  statusFailed: '发送失败',
  statusLoading: '加载中...',
  statusSaved: '已保存',
  statusComposing: '撰写中',
  errorNetwork: '网络错误',
  errorTimeout: '连接超时',
  errorAuth: '认证失败',
  errorServer: '服务器错误',
  errorUnknown: '未知错误',
  timeJustNow: '刚刚',
  timeMinutesAgo: _zhMinutesAgo,
  timeHoursAgo: _zhHoursAgo,
  timeDaysAgo: _zhDaysAgo,
  timeMonthsAgo: _zhMonthsAgo,
  timeYearsAgo: _zhYearsAgo,
  mailCount: _zhMailCount,
  unreadCount: _zhUnreadCount,
);

String _zhMinutesAgo(int n) => '$n 分钟前';
String _zhHoursAgo(int n) => '$n 小时前';
String _zhDaysAgo(int n) => '$n 天前';
String _zhMonthsAgo(int n) => '$n 个月前';
String _zhYearsAgo(int n) => '$n 年前';
String _zhMailCount(int n) => '$n 封邮件';
String _zhUnreadCount(int n) => '$n 封未读';

String _zhTwMailCount(int n) => '$n 封郵件';
String _zhTwUnreadCount(int n) => '$n 封未讀';

/// 繁体中文
const _zhTW = _Strings(
  appName: '汐源信箱',
  appDescription: '潮汐之源，連接無限',
  buttonOk: '確定',
  buttonCancel: '取消',
  buttonSave: '儲存',
  buttonDelete: '刪除',
  buttonEdit: '編輯',
  buttonSend: '傳送',
  buttonReply: '回覆',
  buttonForward: '轉寄',
  buttonCompose: '撰寫',
  folderInbox: '收件匣',
  folderSent: '已傳送',
  folderDrafts: '草稿',
  folderTrash: '垃圾桶',
  folderSpam: '垃圾郵件',
  folderArchive: '封存',
  statusSending: '傳送中...',
  statusSent: '已傳送',
  statusFailed: '傳送失敗',
  statusLoading: '載入中...',
  statusSaved: '已儲存',
  statusComposing: '撰寫中',
  errorNetwork: '網路錯誤',
  errorTimeout: '連線逾時',
  errorAuth: '驗證失敗',
  errorServer: '伺服器錯誤',
  errorUnknown: '未知錯誤',
  timeJustNow: '剛剛',
  timeMinutesAgo: _zhMinutesAgo,
  timeHoursAgo: _zhHoursAgo,
  timeDaysAgo: _zhDaysAgo,
  timeMonthsAgo: _zhMonthsAgo,
  timeYearsAgo: _zhYearsAgo,
  mailCount: _zhTwMailCount,
  unreadCount: _zhTwUnreadCount,
);

/// 英语 (美式)
const _enUS = _Strings(
  appName: 'XiYuan Mailbox',
  appDescription: 'Tidal Origins, Connecting Infinity',
  buttonOk: 'OK',
  buttonCancel: 'Cancel',
  buttonSave: 'Save',
  buttonDelete: 'Delete',
  buttonEdit: 'Edit',
  buttonSend: 'Send',
  buttonReply: 'Reply',
  buttonForward: 'Forward',
  buttonCompose: 'Compose',
  folderInbox: 'Inbox',
  folderSent: 'Sent',
  folderDrafts: 'Drafts',
  folderTrash: 'Trash',
  folderSpam: 'Spam',
  folderArchive: 'Archive',
  statusSending: 'Sending...',
  statusSent: 'Sent',
  statusFailed: 'Failed',
  statusLoading: 'Loading...',
  statusSaved: 'Saved',
  statusComposing: 'Composing',
  errorNetwork: 'Network error',
  errorTimeout: 'Connection timeout',
  errorAuth: 'Authentication failed',
  errorServer: 'Server error',
  errorUnknown: 'Unknown error',
  timeJustNow: 'Just now',
  timeMinutesAgo: _enMinutesAgo,
  timeHoursAgo: _enHoursAgo,
  timeDaysAgo: _enDaysAgo,
  timeMonthsAgo: _enMonthsAgo,
  timeYearsAgo: _enYearsAgo,
  mailCount: _enMailCount,
  unreadCount: _enUnreadCount,
);

String _enPlural(int n, String singular, String plural) =>
    n == 1 ? '$n $singular' : '$n $plural';
String _enMinutesAgo(int n) => _enPlural(n, 'minute ago', 'minutes ago');
String _enHoursAgo(int n) => _enPlural(n, 'hour ago', 'hours ago');
String _enDaysAgo(int n) => _enPlural(n, 'day ago', 'days ago');
String _enMonthsAgo(int n) => _enPlural(n, 'month ago', 'months ago');
String _enYearsAgo(int n) => _enPlural(n, 'year ago', 'years ago');
String _enMailCount(int n) => _enPlural(n, 'mail', 'mails');
String _enUnreadCount(int n) => _enPlural(n, 'unread', 'unread');

/// 英语 (英式)
const _enGB = _Strings(
  appName: 'XiYuan Mailbox',
  appDescription: 'Tidal Origins, Connecting Infinity',
  buttonOk: 'OK',
  buttonCancel: 'Cancel',
  buttonSave: 'Save',
  buttonDelete: 'Delete',
  buttonEdit: 'Edit',
  buttonSend: 'Send',
  buttonReply: 'Reply',
  buttonForward: 'Forward',
  buttonCompose: 'Compose',
  folderInbox: 'Inbox',
  folderSent: 'Sent',
  folderDrafts: 'Drafts',
  folderTrash: 'Rubbish',
  folderSpam: 'Spam',
  folderArchive: 'Archive',
  statusSending: 'Sending...',
  statusSent: 'Sent',
  statusFailed: 'Failed',
  statusLoading: 'Loading...',
  statusSaved: 'Saved',
  statusComposing: 'Composing',
  errorNetwork: 'Network error',
  errorTimeout: 'Connection timeout',
  errorAuth: 'Authentication failed',
  errorServer: 'Server error',
  errorUnknown: 'Unknown error',
  timeJustNow: 'Just now',
  timeMinutesAgo: _enMinutesAgo,
  timeHoursAgo: _enHoursAgo,
  timeDaysAgo: _enDaysAgo,
  timeMonthsAgo: _enMonthsAgo,
  timeYearsAgo: _enYearsAgo,
  mailCount: _enMailCount,
  unreadCount: _enUnreadCount,
);

String _jaMinutesAgo(int n) => '$n 分前';
String _jaHoursAgo(int n) => '$n 時間前';
String _jaDaysAgo(int n) => '$n 日前';
String _jaMonthsAgo(int n) => '$n ヶ月前';
String _jaYearsAgo(int n) => '$n 年前';
String _jaMailCount(int n) => '$n 件のメール';
String _jaUnreadCount(int n) => '$n 件の未読';

/// 日语
const _jaJP = _Strings(
  appName: '汐源メール',
  appDescription: '潮汐の源、無限を繋ぐ',
  buttonOk: 'OK',
  buttonCancel: 'キャンセル',
  buttonSave: '保存',
  buttonDelete: '削除',
  buttonEdit: '編集',
  buttonSend: '送信',
  buttonReply: '返信',
  buttonForward: '転送',
  buttonCompose: '作成',
  folderInbox: '受信箱',
  folderSent: '送信済み',
  folderDrafts: '下書き',
  folderTrash: 'ゴミ箱',
  folderSpam: '迷惑メール',
  folderArchive: 'アーカイブ',
  statusSending: '送信中...',
  statusSent: '送信完了',
  statusFailed: '送信失敗',
  statusLoading: '読み込み中...',
  statusSaved: '保存済み',
  statusComposing: '作成中',
  errorNetwork: 'ネットワークエラー',
  errorTimeout: '接続タイムアウト',
  errorAuth: '認証失敗',
  errorServer: 'サーバーエラー',
  errorUnknown: '不明なエラー',
  timeJustNow: 'たった今',
  timeMinutesAgo: _jaMinutesAgo,
  timeHoursAgo: _jaHoursAgo,
  timeDaysAgo: _jaDaysAgo,
  timeMonthsAgo: _jaMonthsAgo,
  timeYearsAgo: _jaYearsAgo,
  mailCount: _jaMailCount,
  unreadCount: _jaUnreadCount,
);

String _koMinutesAgo(int n) => '$n분 전';
String _koHoursAgo(int n) => '$n시간 전';
String _koDaysAgo(int n) => '$n일 전';
String _koMonthsAgo(int n) => '$n개월 전';
String _koYearsAgo(int n) => '$n년 전';
String _koMailCount(int n) => '$n통의 메일';
String _koUnreadCount(int n) => '$n통의 읽지 않은 메일';

/// 韩语
const _koKR = _Strings(
  appName: '시위안 메일',
  appDescription: '조수의 원천, 무한을 잇다',
  buttonOk: '확인',
  buttonCancel: '취소',
  buttonSave: '저장',
  buttonDelete: '삭제',
  buttonEdit: '편집',
  buttonSend: '보내기',
  buttonReply: '답장',
  buttonForward: '전달',
  buttonCompose: '작성',
  folderInbox: '받은편지함',
  folderSent: '보낸편지함',
  folderDrafts: '임시보관함',
  folderTrash: '휴지통',
  folderSpam: '스팸',
  folderArchive: '보관',
  statusSending: '전송 중...',
  statusSent: '전송 완료',
  statusFailed: '전송 실패',
  statusLoading: '로딩 중...',
  statusSaved: '저장됨',
  statusComposing: '작성 중',
  errorNetwork: '네트워크 오류',
  errorTimeout: '연결 시간 초과',
  errorAuth: '인증 실패',
  errorServer: '서버 오류',
  errorUnknown: '알 수 없는 오류',
  timeJustNow: '방금',
  timeMinutesAgo: _koMinutesAgo,
  timeHoursAgo: _koHoursAgo,
  timeDaysAgo: _koDaysAgo,
  timeMonthsAgo: _koMonthsAgo,
  timeYearsAgo: _koYearsAgo,
  mailCount: _koMailCount,
  unreadCount: _koUnreadCount,
);

String _deMinutesAgo(int n) => 'vor $n Minute${n == 1 ? '' : 'n'}';
String _deHoursAgo(int n) => 'vor $n Stunde${n == 1 ? '' : 'n'}';
String _deDaysAgo(int n) => 'vor $n Tag${n == 1 ? '' : 'en'}';
String _deMonthsAgo(int n) => 'vor $n Monat${n == 1 ? '' : 'en'}';
String _deYearsAgo(int n) => 'vor $n Jahr${n == 1 ? '' : 'en'}';
String _deMailCount(int n) => '$n E-Mail${n == 1 ? '' : 's'}';
String _deUnreadCount(int n) => '$n ungelesen';

/// 德语
const _deDE = _Strings(
  appName: 'XiYuan Postfach',
  appDescription: 'Gezeitenquellen, Unendlich verbinden',
  buttonOk: 'OK',
  buttonCancel: 'Abbrechen',
  buttonSave: 'Speichern',
  buttonDelete: 'Löschen',
  buttonEdit: 'Bearbeiten',
  buttonSend: 'Senden',
  buttonReply: 'Antworten',
  buttonForward: 'Weiterleiten',
  buttonCompose: 'Verfassen',
  folderInbox: 'Posteingang',
  folderSent: 'Gesendet',
  folderDrafts: 'Entwürfe',
  folderTrash: 'Papierkorb',
  folderSpam: 'Spam',
  folderArchive: 'Archiv',
  statusSending: 'Wird gesendet...',
  statusSent: 'Gesendet',
  statusFailed: 'Fehlgeschlagen',
  statusLoading: 'Wird geladen...',
  statusSaved: 'Gespeichert',
  statusComposing: 'Wird verfasst',
  errorNetwork: 'Netzwerkfehler',
  errorTimeout: 'Verbindungszeitüberschreitung',
  errorAuth: 'Authentifizierung fehlgeschlagen',
  errorServer: 'Serverfehler',
  errorUnknown: 'Unbekannter Fehler',
  timeJustNow: 'Gerade eben',
  timeMinutesAgo: _deMinutesAgo,
  timeHoursAgo: _deHoursAgo,
  timeDaysAgo: _deDaysAgo,
  timeMonthsAgo: _deMonthsAgo,
  timeYearsAgo: _deYearsAgo,
  mailCount: _deMailCount,
  unreadCount: _deUnreadCount,
);

String _frMinutesAgo(int n) => 'il y a $n minute${n > 1 ? 's' : ''}';
String _frHoursAgo(int n) => 'il y a $n heure${n > 1 ? 's' : ''}';
String _frDaysAgo(int n) => 'il y a $n jour${n > 1 ? 's' : ''}';
String _frMonthsAgo(int n) => 'il y a $n mois';
String _frYearsAgo(int n) => 'il y a $n an${n > 1 ? 's' : ''}';
String _frMailCount(int n) => '$n courriel${n > 1 ? 's' : ''}';
String _frUnreadCount(int n) => '$n non lu${n > 1 ? 's' : ''}';

/// 法语
const _frFR = _Strings(
  appName: 'XiYuan Messagerie',
  appDescription: "Sources des marées, connecter l'infini",
  buttonOk: 'OK',
  buttonCancel: 'Annuler',
  buttonSave: 'Enregistrer',
  buttonDelete: 'Supprimer',
  buttonEdit: 'Modifier',
  buttonSend: 'Envoyer',
  buttonReply: 'Répondre',
  buttonForward: 'Transférer',
  buttonCompose: 'Rédiger',
  folderInbox: 'Boîte de réception',
  folderSent: 'Envoyés',
  folderDrafts: 'Brouillons',
  folderTrash: 'Corbeille',
  folderSpam: 'Spam',
  folderArchive: 'Archive',
  statusSending: 'Envoi en cours...',
  statusSent: 'Envoyé',
  statusFailed: 'Échec',
  statusLoading: 'Chargement...',
  statusSaved: 'Enregistré',
  statusComposing: 'Rédaction',
  errorNetwork: 'Erreur réseau',
  errorTimeout: 'Délai de connexion dépassé',
  errorAuth: "Échec de l'authentification",
  errorServer: 'Erreur serveur',
  errorUnknown: 'Erreur inconnue',
  timeJustNow: "À l'instant",
  timeMinutesAgo: _frMinutesAgo,
  timeHoursAgo: _frHoursAgo,
  timeDaysAgo: _frDaysAgo,
  timeMonthsAgo: _frMonthsAgo,
  timeYearsAgo: _frYearsAgo,
  mailCount: _frMailCount,
  unreadCount: _frUnreadCount,
);

String _esMinutesAgo(int n) => 'hace $n minuto${n > 1 ? 's' : ''}';
String _esHoursAgo(int n) => 'hace $n hora${n > 1 ? 's' : ''}';
String _esDaysAgo(int n) => 'hace $n día${n > 1 ? 's' : ''}';
String _esMonthsAgo(int n) => 'hace $n mes${n > 1 ? 'es' : ''}';
String _esYearsAgo(int n) => 'hace $n año${n > 1 ? 's' : ''}';
String _esMailCount(int n) => '$n correo${n > 1 ? 's' : ''}';
String _esUnreadCount(int n) => '$n sin leer';

/// 西班牙语
const _esES = _Strings(
  appName: 'XiYuan Correo',
  appDescription: 'Orígenes de las mareas, conectando el infinito',
  buttonOk: 'Aceptar',
  buttonCancel: 'Cancelar',
  buttonSave: 'Guardar',
  buttonDelete: 'Eliminar',
  buttonEdit: 'Editar',
  buttonSend: 'Enviar',
  buttonReply: 'Responder',
  buttonForward: 'Reenviar',
  buttonCompose: 'Redactar',
  folderInbox: 'Bandeja de entrada',
  folderSent: 'Enviados',
  folderDrafts: 'Borradores',
  folderTrash: 'Papelera',
  folderSpam: 'Spam',
  folderArchive: 'Archivo',
  statusSending: 'Enviando...',
  statusSent: 'Enviado',
  statusFailed: 'Error',
  statusLoading: 'Cargando...',
  statusSaved: 'Guardado',
  statusComposing: 'Redactando',
  errorNetwork: 'Error de red',
  errorTimeout: 'Tiempo de conexión agotado',
  errorAuth: 'Error de autenticación',
  errorServer: 'Error del servidor',
  errorUnknown: 'Error desconocido',
  timeJustNow: 'Ahora mismo',
  timeMinutesAgo: _esMinutesAgo,
  timeHoursAgo: _esHoursAgo,
  timeDaysAgo: _esDaysAgo,
  timeMonthsAgo: _esMonthsAgo,
  timeYearsAgo: _esYearsAgo,
  mailCount: _esMailCount,
  unreadCount: _esUnreadCount,
);

String _ruMinutesAgo(int n) => '$n минуту назад';
String _ruHoursAgo(int n) => '$n час назад';
String _ruDaysAgo(int n) => '$n день назад';
String _ruMonthsAgo(int n) => '$n месяц назад';
String _ruYearsAgo(int n) => '$n год назад';
String _ruMailCount(int n) => '$n письмо';
String _ruUnreadCount(int n) => '$n непрочитанное';

/// 俄语
const _ruRU = _Strings(
  appName: 'XiYuan Почта',
  appDescription: 'Истоки приливов, соединяя бесконечность',
  buttonOk: 'ОК',
  buttonCancel: 'Отмена',
  buttonSave: 'Сохранить',
  buttonDelete: 'Удалить',
  buttonEdit: 'Редактировать',
  buttonSend: 'Отправить',
  buttonReply: 'Ответить',
  buttonForward: 'Переслать',
  buttonCompose: 'Написать',
  folderInbox: 'Входящие',
  folderSent: 'Отправленные',
  folderDrafts: 'Черновики',
  folderTrash: 'Корзина',
  folderSpam: 'Спам',
  folderArchive: 'Архив',
  statusSending: 'Отправка...',
  statusSent: 'Отправлено',
  statusFailed: 'Ошибка',
  statusLoading: 'Загрузка...',
  statusSaved: 'Сохранено',
  statusComposing: 'Написание',
  errorNetwork: 'Ошибка сети',
  errorTimeout: 'Время ожидания истекло',
  errorAuth: 'Ошибка аутентификации',
  errorServer: 'Ошибка сервера',
  errorUnknown: 'Неизвестная ошибка',
  timeJustNow: 'Только что',
  timeMinutesAgo: _ruMinutesAgo,
  timeHoursAgo: _ruHoursAgo,
  timeDaysAgo: _ruDaysAgo,
  timeMonthsAgo: _ruMonthsAgo,
  timeYearsAgo: _ruYearsAgo,
  mailCount: _ruMailCount,
  unreadCount: _ruUnreadCount,
);

String _ptMinutesAgo(int n) => 'há $n minuto${n > 1 ? 's' : ''}';
String _ptHoursAgo(int n) => 'há $n hora${n > 1 ? 's' : ''}';
String _ptDaysAgo(int n) => 'há $n dia${n > 1 ? 's' : ''}';
String _ptMonthsAgo(int n) => 'há $n mês${n > 1 ? 'es' : ''}';
String _ptYearsAgo(int n) => 'há $n ano${n > 1 ? 's' : ''}';
String _ptMailCount(int n) => '$n e-mail${n > 1 ? 's' : ''}';
String _ptUnreadCount(int n) => '$n não lido${n > 1 ? 's' : ''}';

/// 葡萄牙语 (巴西)
const _ptBR = _Strings(
  appName: 'XiYuan Correio',
  appDescription: 'Origens das marés, conectando o infinito',
  buttonOk: 'OK',
  buttonCancel: 'Cancelar',
  buttonSave: 'Salvar',
  buttonDelete: 'Excluir',
  buttonEdit: 'Editar',
  buttonSend: 'Enviar',
  buttonReply: 'Responder',
  buttonForward: 'Encaminhar',
  buttonCompose: 'Redigir',
  folderInbox: 'Caixa de entrada',
  folderSent: 'Enviados',
  folderDrafts: 'Rascunhos',
  folderTrash: 'Lixeira',
  folderSpam: 'Spam',
  folderArchive: 'Arquivo',
  statusSending: 'Enviando...',
  statusSent: 'Enviado',
  statusFailed: 'Falhou',
  statusLoading: 'Carregando...',
  statusSaved: 'Salvo',
  statusComposing: 'Redigindo',
  errorNetwork: 'Erro de rede',
  errorTimeout: 'Tempo de conexão esgotado',
  errorAuth: 'Falha na autenticação',
  errorServer: 'Erro do servidor',
  errorUnknown: 'Erro desconhecido',
  timeJustNow: 'Agora mesmo',
  timeMinutesAgo: _ptMinutesAgo,
  timeHoursAgo: _ptHoursAgo,
  timeDaysAgo: _ptDaysAgo,
  timeMonthsAgo: _ptMonthsAgo,
  timeYearsAgo: _ptYearsAgo,
  mailCount: _ptMailCount,
  unreadCount: _ptUnreadCount,
);

/// locale 字符串 → 翻译映射
const _translations = <String, _Strings>{
  'zh_CN': _zhCN,
  'zh_TW': _zhTW,
  'en_US': _enUS,
  'en_GB': _enGB,
  'ja_JP': _jaJP,
  'ko_KR': _koKR,
  'de_DE': _deDE,
  'fr_FR': _frFR,
  'es_ES': _esES,
  'ru_RU': _ruRU,
  'pt_BR': _ptBR,
};

/// 汐源邮箱本地化
/// 替代 Lua XiYuanI18n (翻译) + XiYuanLocale (格式化)
class AppLocalizations {
  final Locale locale;
  final _Strings _s;

  AppLocalizations(this.locale) : _s = _resolve(locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  /// 解析 locale → _Strings
  static _Strings _resolve(Locale locale) {
    final tag = '${locale.languageCode}_${locale.countryCode ?? ""}';
    // 精确匹配
    if (_translations.containsKey(tag)) return _translations[tag]!;
    // 语言匹配
    for (final entry in _translations.entries) {
      if (entry.key.startsWith(locale.languageCode)) return entry.value;
    }
    return _enUS; // 回退
  }

  // ── 通用 ──
  String get appName => _s.appName;
  String get appDescription => _s.appDescription;

  // ── 按钮 ──
  String get buttonOk => _s.buttonOk;
  String get buttonCancel => _s.buttonCancel;
  String get buttonSave => _s.buttonSave;
  String get buttonDelete => _s.buttonDelete;
  String get buttonEdit => _s.buttonEdit;
  String get buttonSend => _s.buttonSend;
  String get buttonReply => _s.buttonReply;
  String get buttonForward => _s.buttonForward;
  String get buttonCompose => _s.buttonCompose;

  // ── 邮件夹 ──
  String get folderInbox => _s.folderInbox;
  String get folderSent => _s.folderSent;
  String get folderDrafts => _s.folderDrafts;
  String get folderTrash => _s.folderTrash;
  String get folderSpam => _s.folderSpam;
  String get folderArchive => _s.folderArchive;

  // ── 状态 ──
  String get statusSending => _s.statusSending;
  String get statusSent => _s.statusSent;
  String get statusFailed => _s.statusFailed;
  String get statusLoading => _s.statusLoading;
  String get statusSaved => _s.statusSaved;
  String get statusComposing => _s.statusComposing;

  // ── 错误 ──
  String get errorNetwork => _s.errorNetwork;
  String get errorTimeout => _s.errorTimeout;
  String get errorAuth => _s.errorAuth;
  String get errorServer => _s.errorServer;
  String get errorUnknown => _s.errorUnknown;

  // ── 时间 ──
  String get timeJustNow => _s.timeJustNow;
  String timeMinutesAgo(int n) => _s.timeMinutesAgo(n);
  String timeHoursAgo(int n) => _s.timeHoursAgo(n);
  String timeDaysAgo(int n) => _s.timeDaysAgo(n);
  String timeMonthsAgo(int n) => _s.timeMonthsAgo(n);
  String timeYearsAgo(int n) => _s.timeYearsAgo(n);

  // ── 计数 ──
  String mailCount(int n) => _s.mailCount(n);
  String unreadCount(int n) => _s.unreadCount(n);

  /// 格式化相对时间 (替代 XiYuanI18n:format_relative / XiYuanLocale:format_relative)
  String formatRelativeTime(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inSeconds < 60) return timeJustNow;
    if (diff.inMinutes < 60) return timeMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return timeHoursAgo(diff.inHours);
    if (diff.inDays < 30) return timeDaysAgo(diff.inDays);
    if (diff.inDays < 365) return timeMonthsAgo((diff.inDays / 30).floor());
    return timeYearsAgo((diff.inDays / 365).floor());
  }

  /// 格式化字节大小 (替代 XiYuanLocale:format_bytes)
  static String formatBytes(int bytes) {
    const units = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];
    double value = bytes.toDouble();
    int i = 0;
    while (value >= 1024 && i < units.length - 1) {
      value /= 1024;
      i++;
    }
    return i == 0
        ? '${value.toInt()} ${units[i]}'
        : '${value.toStringAsFixed(2)} ${units[i]}';
  }
}
