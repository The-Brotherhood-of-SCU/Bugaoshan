import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:bugaoshan/services/github_resource_service.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/beijing_time.dart';
import 'package:bugaoshan/utils/calendar_event_utils.dart';
import 'package:bugaoshan/utils/json_utils.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// CCFDDL 学术会议截止日期数据与日历导出服务。
///
/// 通过 GitHub 或官网读取目录和录用率。原始 JSON 只在应用支持目录缓存，
/// SharedPreferences 记录上次更新时间、收藏、时区偏好和上次选中的页签。
class CcfddlService {
  static const String _tag = 'CcfddlService';

  static const String githubConfUrl =
      'https://raw.githubusercontent.com/ccfddl/ccfddl.github.io/page/conference/allconf.json';
  static const String githubAccUrl =
      'https://raw.githubusercontent.com/ccfddl/ccfddl.github.io/page/conference/allacc.json';

  static const String officialConfUrl =
      'https://ccfddl.com/conference/allconf.json';
  static const String officialAccUrl =
      'https://ccfddl.com/conference/allacc.json';

  static const String cacheTimestampKey = 'ccfddl_cached_timestamp_ms';
  static const String favoritesKey = 'ccfddl_favorite_keys';
  static const String displayUtc8Key = 'ccfddl_display_utc8';
  static const String lastTabKey = 'ccfddl_last_tab';

  static const String _confCacheFileName = 'allconf.json';
  static const String _accCacheFileName = 'allacc.json';

  static const Duration _singleTryTimeout = Duration(seconds: 6);

  final SharedPreferences _prefs;
  final GithubResourceService _githubResource;
  final Future<http.Response> Function(Uri) _getOfficial;
  final Future<Directory?> Function()? cacheDirectoryProvider;

  CcfddlService(
    this._prefs,
    this._githubResource, {
    http.Client? fallbackClient,
    this.cacheDirectoryProvider,
  }) : _getOfficial = fallbackClient?.get ?? http.get;

  /// 容错读取时间戳（兼容鸿蒙等平台可能回传的 num 类型或损坏值）。
  DateTime? get lastUpdated {
    final raw = _prefs.get(cacheTimestampKey);
    return switch (raw) {
      int ms when ms > 0 => DateTime.fromMillisecondsSinceEpoch(ms),
      num ms when ms.isFinite && ms > 0 => DateTime.fromMillisecondsSinceEpoch(
        ms.toInt(),
      ),
      _ => null,
    };
  }

  /// 容错读取收藏列表（对齐 `AppConfigProvider` 启动配置容错规范）。
  Set<String> loadFavoriteKeys() {
    final raw = _prefs.get(favoritesKey);
    if (raw is List && raw.every((item) => item is String)) {
      return Set<String>.from(raw);
    }
    return <String>{};
  }

  Future<void> saveFavoriteKeys(Set<String> keys) async {
    final sorted = keys.toList()..sort();
    await _prefs.setStringList(favoritesKey, sorted);
  }

  bool loadDisplayUtc8() => switch (_prefs.get(displayUtc8Key)) {
    bool enabled => enabled,
    _ => true,
  };

  Future<void> saveDisplayUtc8(bool value) async {
    await _prefs.setBool(displayUtc8Key, value);
  }

  int loadLastTab(int tabCount) => switch (_prefs.get(lastTabKey)) {
    int index when index >= 0 && index < tabCount => index,
    _ => 0,
  };

  Future<void> saveLastTab(int index) async {
    if (_prefs.get(lastTabKey) == index) return;
    try {
      await _prefs.setInt(lastTabKey, index);
    } catch (error, stackTrace) {
      AppLog.e(_tag, '保存会议页签失败', error: error, stackTrace: stackTrace);
    }
  }

  /// 异步读取本地文件缓存并在后台 Isolate 解码（无网络开销，不卡主线程）。
  Future<List<CcfddlConference>?> loadCachedConferences() async {
    final dir = await _cacheDirectory();
    if (dir == null) return null;
    final rawConf = await _readCache(dir, _confCacheFileName);
    if (rawConf == null || rawConf.isEmpty) return null;
    final rawAcc = await _readCache(dir, _accCacheFileName);
    try {
      final decoded = await _decodeCatalogAsync(rawConf, rawAcc);
      if (decoded.conferences.isEmpty) {
        await _deleteCache(dir, _confCacheFileName);
        return null;
      }
      return decoded.conferences;
    } catch (e, stackTrace) {
      AppLog.e(_tag, '读取本地 CCFDDL 缓存失败', error: e, stackTrace: stackTrace);
      // 损坏缓存无法自愈，删除后下次刷新/启动可重新落盘干净数据。
      await _deleteCache(dir, _confCacheFileName);
      return null;
    }
  }

  /// 并发拉取远程会议目录与录用率数据，后台解码并校验有效后再原子落盘缓存。
  Future<List<CcfddlConference>> fetchRemoteConferences({DateTime? now}) async {
    // 录用率独立请求，失败不阻断主目录。
    final accFuture =
        _fetchWithFallback<String?>(
          githubUrl: githubAccUrl,
          officialUrl: officialAccUrl,
          decode: (text) => text,
        ).catchError((Object e, StackTrace stackTrace) {
          AppLog.w(
            _tag,
            '拉取 CCFDDL 录用率失败，尝试复用本地录用率缓存',
            error: e,
            stackTrace: stackTrace,
          );
          return null;
        });

    // 镜像或网关可能以 200 返回 HTML、损坏的 JSON 或空目录。
    // 在每个候选源内完成解码与校验，只缓存实际通过校验的正文。
    final (rawConf, rawAcc, decoded) = await _fetchWithFallback(
      githubUrl: githubConfUrl,
      officialUrl: officialConfUrl,
      decode: (text) async {
        final acc = await accFuture;
        final catalog = await _decodeCatalogAsync(text, acc);
        if (catalog.conferences.isEmpty) {
          throw const FormatException('CCFDDL conference list is empty');
        }
        return (text, acc, catalog);
      },
    );
    final dir = await _cacheDirectory();
    var confs = decoded.conferences;
    if (dir != null) {
      if (!decoded.accValid) {
        final cached = await _readCache(dir, _accCacheFileName);
        if (cached != null) {
          confs = (await _decodeCatalogAsync(rawConf, cached)).conferences;
        }
      }
      try {
        await dir.create(recursive: true);
        await _writeCache(dir, _confCacheFileName, rawConf);
        await _prefs.setInt(
          cacheTimestampKey,
          (now ?? DateTime.now()).millisecondsSinceEpoch,
        );
        if (decoded.accValid && rawAcc != null) {
          await _writeCache(dir, _accCacheFileName, rawAcc);
        }
      } catch (e, stackTrace) {
        AppLog.w(
          _tag,
          '无法保存会议缓存，本次仍使用已下载的数据',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }

    AppLog.i(_tag, 'CCFDDL 数据刷新成功，共 ${confs.length} 个会议系列');
    return confs;
  }

  Future<({List<CcfddlConference> conferences, bool accValid})>
  _decodeCatalogAsync(String rawConf, String? rawAcc) async {
    final result = await Isolate.run(
      () => _parseAndAttachSync(rawConf, rawAcc),
    );
    final unresolved = {
      for (final conf in result.conferences)
        for (final edition in conf.editions)
          for (final m in edition.milestones)
            if (m.isUnresolved) m.timezone,
    };
    if (unresolved.isNotEmpty) {
      AppLog.w(_tag, '检测到未解析的 CCFDDL 时区: ${unresolved.join(', ')}');
    }
    if (rawAcc != null && !result.accValid) {
      AppLog.w(_tag, '录用率内容无效，保留会议目录');
    }
    return result;
  }

  static ({List<CcfddlConference> conferences, bool accValid})
  _parseAndAttachSync(String rawConf, String? rawAcc) {
    final confs = parseConferencesJson(rawConf);
    if (rawAcc != null && rawAcc.isNotEmpty) {
      try {
        return _attachAcceptanceValidated(confs, rawAcc);
      } catch (error, stackTrace) {
        AppLog.w(_tag, '录用率解析失败', error: error, stackTrace: stackTrace);
      }
    }
    return (conferences: confs, accValid: false);
  }

  Future<Directory?> _cacheDirectory() async {
    try {
      final base =
          await (cacheDirectoryProvider ?? getApplicationSupportDirectory)();
      return base == null ? null : Directory(path.join(base.path, 'ccfddl'));
    } catch (e, stackTrace) {
      AppLog.w(_tag, '会议缓存目录不可用', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  Future<String?> _readCache(Directory dir, String name) async {
    final file = File(path.join(dir.path, name));
    try {
      return await file.exists() ? await file.readAsString() : null;
    } catch (e, stackTrace) {
      AppLog.w(_tag, '无法读取会议缓存 $name', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  Future<void> _writeCache(Directory dir, String name, String content) async {
    final target = path.join(dir.path, name);
    final temp = await File('$target.tmp').writeAsString(content, flush: true);
    await temp.rename(target);
  }

  Future<void> _deleteCache(Directory dir, String name) async {
    try {
      final file = File(path.join(dir.path, name));
      if (await file.exists()) await file.delete();
    } catch (e, stackTrace) {
      AppLog.w(_tag, '无法删除损坏的会议缓存 $name', error: e, stackTrace: stackTrace);
    }
  }

  Future<T> _fetchWithFallback<T>({
    required String githubUrl,
    required String officialUrl,
    required FutureOr<T> Function(String text) decode,
  }) async {
    try {
      final resp = await _githubResource.get(
        githubUrl,
        timeout: _singleTryTimeout,
      );
      return await decode(utf8.decode(resp.bodyBytes));
    } catch (error, stackTrace) {
      AppLog.w(
        _tag,
        'GitHub 数据源不可用，回退官方站点 ($officialUrl)',
        error: error,
        stackTrace: stackTrace,
      );
    }

    final resp = await _getOfficial(Uri.parse(officialUrl))
        .timeout(_singleTryTimeout);
    if (resp.statusCode != 200) {
      throw GithubResourceException(resp.statusCode, officialUrl);
    }
    return decode(utf8.decode(resp.bodyBytes));
  }

  /// 解析 `allconf.json` 正文。
  static List<CcfddlConference> parseConferencesJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      throw const FormatException('CCFDDL allconf.json root must be a List');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(CcfddlConference.fromJson)
        .where((conf) => conf.title.isNotEmpty)
        .toList();
  }

  /// 优先按 `conference_key` 关联，仅在缺少键且会议名唯一时按名称匹配。
  static List<CcfddlConference> attachAcceptanceJson(
    List<CcfddlConference> conferences,
    String rawAccJson,
  ) => _attachAcceptanceValidated(conferences, rawAccJson).conferences;

  static ({List<CcfddlConference> conferences, bool accValid})
  _attachAcceptanceValidated(
    List<CcfddlConference> conferences,
    String rawAccJson,
  ) {
    final decoded = jsonDecode(rawAccJson);
    if (decoded is! List) {
      return (conferences: conferences, accValid: false);
    }

    final titleCounts = <String, int>{};
    for (final c in conferences) {
      final lower = c.title.toLowerCase();
      titleCounts[lower] = (titleCounts[lower] ?? 0) + 1;
    }

    final byKey = <String, List<CcfddlAcceptanceRecord>>{};
    final byUniqueTitle = <String, List<CcfddlAcceptanceRecord>>{};

    for (final map in decoded.whereType<Map<String, dynamic>>()) {
      final rawRates = map['accept_rates'];
      if (rawRates is! List) continue;
      final records = rawRates
          .whereType<Map<String, dynamic>>()
          .map(CcfddlAcceptanceRecord.fromJson)
          .where((r) => r.year >= 1900 && r.year <= 2200 && r.rate != null)
          .toList();
      if (records.isEmpty) continue;

      final key = safeString(map['conference_key']).trim().toLowerCase();
      final title = safeString(map['title']).trim().toLowerCase();
      if (key.isNotEmpty) {
        byKey[key] = records;
      } else if (title.isNotEmpty && titleCounts[title] == 1) {
        byUniqueTitle.putIfAbsent(title, () => records);
      }
    }

    // 只有实际匹配到当前目录的有效统计才可替换上次缓存。
    final attached = [
      for (final c in conferences)
        c.withAcceptanceRates(
          byKey[c.conferenceKey.toLowerCase()] ??
              byUniqueTitle[c.title.toLowerCase()] ??
              const [],
        ),
    ];
    return (
      conferences: attached,
      accValid: attached.any((c) => c.acceptanceRates.isNotEmpty),
    );
  }

  /// 生成单个或多个会议未来截止节点的日历导出载荷（统一复用 [CalendarIcsSerializer] 与 [CalendarEventIdentity]）。
  CalendarExportPayload buildCalendarPayload({
    required List<({CcfddlConference conference, CcfddlEdition edition})> items,
    required DateTime nowUtc,
    String fileBaseName = 'CCFDDL_Deadlines',
    CcfddlCalendarLabels? labels,
  }) {
    final resolvedLabels = labels ?? CcfddlCalendarLabels.english;
    final events = <CalendarEventPayload>[];

    for (final entry in items) {
      final conf = entry.conference;
      final edition = entry.edition;
      for (final m in edition.milestones) {
        final utc = m.utcTime;
        if (utc == null || !utc.isAfter(nowUtc)) continue;
        // 载荷按 Asia/Shanghai 读取年月日时分秒。用 UTC 容器保存北京墙钟时间，
        // 避免设备本地夏令时跳变改写时间分量或改变一小时的窗口。
        final cstEnd = utc.toUtc().add(kBeijingUtcOffset);
        final kindLabel = resolvedLabels.milestoneLabel(m.kind);
        final roundSuffix = edition.roundCount > 1 ? ' (R${m.round})' : '';
        final title =
            '[CCF-${conf.rank.ccf}] ${conf.title} ${edition.year} $kindLabel$roundSuffix';
        final descLines = <String>[
          conf.description,
          'CCF: ${conf.rank.ccf}'
              '${conf.rank.core != null ? " | CORE: ${conf.rank.core}" : ""}'
              '${conf.rank.thcpl != null ? " | TH-CPL: ${conf.rank.thcpl}" : ""}',
          resolvedLabels.originalDeadline('${m.rawLocalTime} (${m.timezone})'),
          if (m.comment != null && m.comment!.isNotEmpty)
            resolvedLabels.note(m.comment!),
          if (edition.date.isNotEmpty)
            resolvedLabels.conferenceDate(edition.date),
          if (edition.link.isNotEmpty) resolvedLabels.website(edition.link),
        ];

        events.add(
          CalendarEventPayload(
            start: cstEnd.subtract(const Duration(hours: 1)),
            end: cstEnd,
            title: title,
            location: edition.place,
            description: descLines.join('\n'),
            // 事件窗口本身覆盖截止前 1 小时；在事件开始时触发系统日历提醒。
            alarmMinutesBefore: 0,
            uid: CalendarEventIdentity.ccfddlUid(
              conferenceKey: conf.conferenceKey,
              year: edition.year,
              fieldName: m.kind.fieldName,
              round: m.round,
            ),
          ),
        );
      }
    }

    final sanitized = CalendarIcsSerializer.safeFileName(
      fileBaseName,
      allowHyphen: true,
    );
    return CalendarExportPayload.fromEvents(
      fileName: '$sanitized.ics',
      productName: 'CCFDDL Deadlines',
      events: events,
    );
  }
}

/// 日历导出事件文案；不传入时保持英文默认文案。
class CcfddlCalendarLabels {
  final String abstractDeadline;
  final String submissionDeadline;
  final String rebuttalDeadline;
  final String notification;
  final String Function(String value) originalDeadline;
  final String Function(String value) note;
  final String Function(String value) conferenceDate;
  final String Function(String value) website;

  const CcfddlCalendarLabels({
    required this.abstractDeadline,
    required this.submissionDeadline,
    required this.rebuttalDeadline,
    required this.notification,
    required this.originalDeadline,
    required this.note,
    required this.conferenceDate,
    required this.website,
  });

  static final CcfddlCalendarLabels english = CcfddlCalendarLabels(
    abstractDeadline: 'Abstract Deadline',
    submissionDeadline: 'Submission Deadline',
    rebuttalDeadline: 'Rebuttal Deadline',
    notification: 'Notification',
    originalDeadline: (value) => 'Original Deadline: $value',
    note: (value) => 'Note: $value',
    conferenceDate: (value) => 'Conference Date: $value',
    website: (value) => 'Website: $value',
  );

  String milestoneLabel(CcfddlMilestoneKind kind) => switch (kind) {
    CcfddlMilestoneKind.abstractDeadline => abstractDeadline,
    CcfddlMilestoneKind.submissionDeadline => submissionDeadline,
    CcfddlMilestoneKind.rebuttalDeadline => rebuttalDeadline,
    CcfddlMilestoneKind.decisionDeadline => notification,
  };
}
