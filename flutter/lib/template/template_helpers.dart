/// 模板助手函数
/// 替代 Lua XiYuanTemplateHelpers.lua (437行)
library;

import 'dart:convert';

/// 注册默认助手函数
/// 替代 Lua XiYuanTemplateHelpers.register_default_helpers
Map<String, Function> defaultHelpers() {
  return {
    // 格式化日期
    'date': (String format, [int? timestamp]) {
      final dt = timestamp != null
          ? DateTime.fromMillisecondsSinceEpoch(timestamp * 1000)
          : DateTime.now();
      return _formatDate(dt, format);
    },

    // 大小写
    'upper': (String? str) => str?.toUpperCase() ?? '',
    'lower': (String? str) => str?.toLowerCase() ?? '',
    'capitalize': (String? str) {
      if (str == null || str.isEmpty) return '';
      return str[0].toUpperCase() + str.substring(1).toLowerCase();
    },

    // 截断
    'truncate': (String? str, [int length = 50, String suffix = '...']) {
      if (str == null || str.length <= length) return str ?? '';
      return str.substring(0, length) + suffix;
    },

    // 替换
    'replace': (String? str, String from, String to) {
      if (str == null) return '';
      return str.replaceAll(from, to);
    },

    // 默认值
    'default': (dynamic value, String defaultValue) {
      if (value == null || value == '') return defaultValue;
      return value;
    },

    // 比较
    'eq': (dynamic a, dynamic b) => a == b,
    'ne': (dynamic a, dynamic b) => a != b,
    'gt': (dynamic a, dynamic b) {
      if (a is num && b is num) return a > b;
      return false;
    },
    'lt': (dynamic a, dynamic b) {
      if (a is num && b is num) return a < b;
      return false;
    },

    // 逻辑
    'and': (List<dynamic> args) => args.every((a) => a != null && a != false),
    'or': (List<dynamic> args) => args.any((a) => a != null && a != false),

    // 长度
    'length': (dynamic arr) {
      if (arr is List) return arr.length;
      if (arr is String) return arr.length;
      if (arr is Map) return arr.length;
      return 0;
    },

    // 重复
    'repeat': (String str, [int count = 1]) => str * count,

    // 分割
    'split': (String? str, [String sep = ' ']) {
      if (str == null) return <String>[];
      return str.split(RegExp(RegExp.escape(sep)));
    },

    // 连接
    'join': (dynamic arr, [String sep = ', ']) {
      if (arr is List) return arr.join(sep);
      return arr.toString();
    },

    // 去除空白
    'trim': (String? str) => str?.trim() ?? '',

    // 缩进
    'indent': (String str, [int spaces = 2]) {
      final prefix = ' ' * spaces;
      return prefix + str.replaceAll('\n', '\n$prefix');
    },

    // 填充
    'leftPad': (String str, int width, [String char = ' ']) {
      final pad = char * (width - str.length).clamp(0, width);
      return pad + str;
    },
    'rightPad': (String str, int width, [String char = ' ']) {
      final pad = char * (width - str.length).clamp(0, width);
      return str + pad;
    },

    // HTML
    'stripTags': (String? str) {
      if (str == null) return '';
      return str.replaceAll(RegExp(r'<[^>]+>'), '');
    },
    'nl2br': (String? str) {
      if (str == null) return '';
      return str.replaceAll('\n', '<br>');
    },

    // JSON
    'jsonEncode': (dynamic obj) => jsonEncode(obj),
  };
}

/// 简单日期格式化 (不依赖 intl)
String _formatDate(DateTime dt, String format) {
  return format
      .replaceAll('YYYY', dt.year.toString().padLeft(4, '0'))
      .replaceAll('MM', dt.month.toString().padLeft(2, '0'))
      .replaceAll('DD', dt.day.toString().padLeft(2, '0'))
      .replaceAll('HH', dt.hour.toString().padLeft(2, '0'))
      .replaceAll('mm', dt.minute.toString().padLeft(2, '0'))
      .replaceAll('ss', dt.second.toString().padLeft(2, '0'));
}
