import 'dart:convert';

import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/app_logger.dart';

export 'json_values.dart';

/// 安全解析 JSON，失败时通过 [exceptionFactory] 抛出带上下文的异常。
///
/// 异常日志只记录响应长度与解析错误，避免把整页 HTML/网关错误页
/// 原样带入日志或 UI。
Map<String, dynamic> parseJson(
  String body,
  String api,
  Exception Function(String message) exceptionFactory, {
  AppLogger? logger,
}) {
  try {
    return jsonDecode(body) as Map<String, dynamic>;
  } catch (e, logStackTrace) {
    final report = logger?.e ?? AppLog.e;
    report(
      'JsonUtils',
      '[$api] JSON 解析失败(len=${body.length})',
      error: e,
      stackTrace: logStackTrace,
    );
    throw exceptionFactory('[$api] 响应解析失败');
  }
}

/// 安全解析 JSON 数组，失败时通过 [exceptionFactory] 抛出带上下文的异常。
///
/// 日志策略与 [parseJson] 相同：记录响应长度与解析错误，不记录响应正文。
List<dynamic> parseJsonList(
  String body,
  String api,
  Exception Function(String message) exceptionFactory, {
  AppLogger? logger,
}) {
  try {
    return jsonDecode(body) as List<dynamic>;
  } catch (e, logStackTrace) {
    final report = logger?.e ?? AppLog.e;
    report(
      'JsonUtils',
      '[$api] JSON 数组解析失败(len=${body.length})',
      error: e,
      stackTrace: logStackTrace,
    );
    throw exceptionFactory('[$api] 响应解析失败');
  }
}
