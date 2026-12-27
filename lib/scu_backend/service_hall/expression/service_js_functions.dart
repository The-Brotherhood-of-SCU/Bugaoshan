part of 'service_js_engine.dart';

/// 仅注册本地纯函数。单选在控制器内是字符串，多选为字符串列表。
/// 校历时间按同一时区比较，兼容预填值末尾被截断的 '+'。
const _helpers = r'''
"use strict";
const first = x => Array.isArray(x) ? (x[0] ?? '') : x;
const indexOf = (x, item) => x.indexOf(String(item));
const includes = (x, item) => indexOf(x, item) !== -1;
const date = x => {
  const s = String(x).replace(/\+$/, '');
  if (!s) return NaN;
  return Date.parse(s.includes('T') ? s : s + 'T00:00:00');
};
const dateDayMinus = (a, b) => (date(b) - date(a)) / 86400000;
''';
