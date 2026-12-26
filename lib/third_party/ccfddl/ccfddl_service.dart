import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/services/github_resource_service.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/beijing_time.dart';
import 'package:bugaoshan/utils/calendar_event_utils.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// CCFDDL 学术会议截止日期数据与日历导出服务。
///
/// 数据源、存储与性能设计：
/// 1. 优先通过 [GithubResourceService] 并发拉取 `ccfddl/ccfddl.github.io` (`page` 分支)
///    发布的 `allconf.json` (~815 KB) 与 `allacc.json` (~226 KB)，复用用户在
///    「网络代理」中开启的 `gh-proxy` 镜像并在失败时回退 GitHub 直连；
/// 2. 若 GitHub 链路不可达，自动回退官方站点 `https://ccfddl.com/conference/*.json`；
/// 3. ~1 MB 原始 JSON 落盘至应用支持目录 `ccfddl/` 子目录（而非写入
///    `SharedPreferences`，避免拖慢每次冷启动的 `SharedPreferences.getInstance()`
///    全量反序列化，且随 `StorageCleanupService.clearDataDirectory()` 一并清理）；
/// 4. 大体积 JSON 解析通过 [Isolate.run] 卸载到后台 Isolate，避免阻塞 UI 帧。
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

  /// 历史版本曾写入 SharedPreferences 的大体积键，读取/迁移时主动清理以消除启动负担。
  static const String legacyCacheConfKey = 'ccfddl_cached_allconf_json';
  static const String legacyCacheAccKey = 'ccfddl_cached_allacc_json';

  static const String cacheTimestampKey = 'ccfddl_cached_timestamp_ms';
  static const String favoritesKey = 'ccfddl_favorite_keys';
  static const String displayUtc8Key = 'ccfddl_display_utc8';

  static const String _cacheSubDirName = 'ccfddl';
  static const String _confCacheFileName = 'allconf.json';
  static const String _accCacheFileName = 'allacc.json';

  static const Duration _singleTryTimeout = Duration(seconds: 6);
  static const int _isolateParseThresholdUtf8Bytes = 32 * 1024;

  final SharedPreferences _prefs;
  final GithubResourceService _githubResource;
  final http.Client? _injectedClient;
  final Future<Directory?> Function()? cacheDirectoryProvider;
  http.Client? _ownedClient;

  /// 无文件系统通道场景（如纯 Widget 测试环境）的进程内兜底缓存。
  String? _memoryConfCache;
  String? _memoryAccCache;

  CcfddlService(
    this._prefs,
    this._githubResource, {
    http.Client? fallbackClient,
    this.cacheDirectoryProvider,
  }) : _injectedClient = fallbackClient;

  http.Client get _fallbackHttp =>
      _injectedClient ?? (_ownedClient ??= http.Client());

  void dispose() {
    _ownedClient?.close();
    _ownedClient = null;
  }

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

  /// 异步读取本地文件缓存并在后台 Isolate 解码（无网络开销，不卡主线程）。
  Future<List<CcfddlConference>?> loadCachedConferences() async {
    final rawConf = await _readCacheBlob(
      fileName: _confCacheFileName,
      legacyPrefsKey: legacyCacheConfKey,
      memoryFallback: _memoryConfCache,
    );
    if (rawConf == null || rawConf.isEmpty) return null;

    final rawAcc = await _readCacheBlob(
      fileName: _accCacheFileName,
      legacyPrefsKey: legacyCacheAccKey,
      memoryFallback: _memoryAccCache,
    );

    try {
      final decoded = await _decodeCatalogAsync(rawConf, rawAcc);
      return decoded.conferences.isEmpty ? null : decoded.conferences;
    } catch (e, stackTrace) {
      AppLog.e(_tag, '读取本地 CCFDDL 缓存失败', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  /// 并发拉取远程会议目录与录用率数据，后台解码并校验有效后再原子落盘缓存。
  Future<List<CcfddlConference>> fetchRemoteConferences({DateTime? now}) async {
    // 主目录与录用率并发请求，首屏网络耗时减半；提前挂载录用率异常处理器，避免主目录失败时产生未捕获异步异常。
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
    final (rawConf, decoded) = await _fetchWithFallback(
      githubUrl: githubConfUrl,
      officialUrl: officialConfUrl,
      decode: (text) async {
        final catalog = await _decodeCatalogAsync(text, await accFuture);
        if (catalog.conferences.isEmpty) {
          throw const FormatException('CCFDDL conference list is empty');
        }
        return (text, catalog);
      },
    );
    final String? freshRawAcc = await accFuture;
    var confs = decoded.conferences;
    if (!decoded.accValid) {
      if (freshRawAcc != null) {
        AppLog.w(_tag, '远程 CCFDDL 录用率内容无效，拒绝覆盖本地缓存并尝试沿用旧缓存');
      }
      final cachedRawAcc = await _readCacheBlob(
        fileName: _accCacheFileName,
        legacyPrefsKey: legacyCacheAccKey,
        memoryFallback: _memoryAccCache,
      );
      if (cachedRawAcc != null && cachedRawAcc.isNotEmpty) {
        final fallbackDecoded = await _decodeCatalogAsync(
          rawConf,
          cachedRawAcc,
        );
        if (fallbackDecoded.accValid) {
          confs = fallbackDecoded.conferences;
        }
      }
    }

    await _writeCacheBlob(
      fileName: _confCacheFileName,
      legacyPrefsKey: legacyCacheConfKey,
      content: rawConf,
      onMemoryFallback: (v) => _memoryConfCache = v,
    );
    if (decoded.accValid && freshRawAcc != null) {
      await _writeCacheBlob(
        fileName: _accCacheFileName,
        legacyPrefsKey: legacyCacheAccKey,
        content: freshRawAcc,
        onMemoryFallback: (v) => _memoryAccCache = v,
      );
    }
    await _prefs.setInt(
      cacheTimestampKey,
      (now ?? DateTime.now()).millisecondsSinceEpoch,
    );

    AppLog.i(_tag, 'CCFDDL 数据刷新成功，共 ${confs.length} 个会议系列');
    return confs;
  }

  Future<({List<CcfddlConference> conferences, bool accValid})>
  _decodeCatalogAsync(String rawConf, String? rawAcc) async {
    final totalUtf8Bytes =
        _utf8ByteLength(rawConf) +
        (rawAcc == null ? 0 : _utf8ByteLength(rawAcc));
    final result = totalUtf8Bytes < _isolateParseThresholdUtf8Bytes
        ? _parseAndAttachSync(rawConf, rawAcc)
        : await Isolate.run(() => _parseAndAttachSync(rawConf, rawAcc));
    _logUnresolvedTimezones(result.conferences);
    return result;
  }

  /// 零分配计算字符串的 UTF-8 编码字节数（用于准确判定 Isolate 卸载阈值）。
  static int _utf8ByteLength(String value) {
    var bytes = 0;
    for (final rune in value.runes) {
      if (rune <= 0x7F) {
        bytes += 1;
      } else if (rune <= 0x7FF) {
        bytes += 2;
      } else if (rune <= 0xFFFF) {
        bytes += 3;
      } else {
        bytes += 4;
      }
    }
    return bytes;
  }

  static void _logUnresolvedTimezones(List<CcfddlConference> confs) {
    final unresolved = <String>{};
    for (final conf in confs) {
      for (final edition in conf.editions) {
        for (final m in edition.milestones) {
          if (m.isUnresolved) {
            unresolved.add(m.timezone);
          }
        }
      }
    }
    if (unresolved.isNotEmpty) {
      final sorted = unresolved.toList()..sort();
      AppLog.w(_tag, '检测到未解析的 CCFDDL 时区: ${sorted.join(', ')}');
    }
  }

  static ({List<CcfddlConference> conferences, bool accValid})
  _parseAndAttachSync(String rawConf, String? rawAcc) {
    final confs = parseConferencesJson(rawConf);
    if (confs.isEmpty || rawAcc == null || rawAcc.isEmpty) {
      return (conferences: confs, accValid: false);
    }
    try {
      return _attachAcceptanceValidated(confs, rawAcc);
    } catch (_) {
      // 录用率副数据源格式异常时不阻断截稿主数据，且不落盘污染缓存。
      return (conferences: confs, accValid: false);
    }
  }

  Future<Directory?> _resolveCacheSubDir() async {
    try {
      final baseDir = cacheDirectoryProvider != null
          ? await cacheDirectoryProvider!()
          : await getApplicationSupportDirectory();
      if (baseDir == null) return null;
      final subDir = Directory(
        '${baseDir.path}${Platform.pathSeparator}$_cacheSubDirName',
      );
      if (!await subDir.exists()) {
        await subDir.create(recursive: true);
      }
      return subDir;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readCacheBlob({
    required String fileName,
    required String legacyPrefsKey,
    required String? memoryFallback,
  }) async {
    final dir = await _resolveCacheSubDir();
    if (dir != null) {
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      if (await file.exists()) {
        try {
          final text = await file.readAsString();
          if (text.isNotEmpty) return text;
        } catch (e) {
          AppLog.w(_tag, '读取缓存文件 $fileName 失败: $e');
        }
      }
    }

    // 兼容迁移并立即清除旧版 SharedPreferences 大字符串键。
    final legacyRaw = _prefs.get(legacyPrefsKey);
    if (legacyRaw is String && legacyRaw.isNotEmpty) {
      await _prefs.remove(legacyPrefsKey);
      if (dir != null) {
        await _atomicWriteFile(
          File('${dir.path}${Platform.pathSeparator}$fileName'),
          legacyRaw,
        );
      }
      return legacyRaw;
    }

    return memoryFallback;
  }

  Future<void> _writeCacheBlob({
    required String fileName,
    required String legacyPrefsKey,
    required String content,
    required void Function(String) onMemoryFallback,
  }) async {
    onMemoryFallback(content);
    if (_prefs.containsKey(legacyPrefsKey)) {
      await _prefs.remove(legacyPrefsKey);
    }
    final dir = await _resolveCacheSubDir();
    if (dir == null) return;
    await _atomicWriteFile(
      File('${dir.path}${Platform.pathSeparator}$fileName'),
      content,
    );
  }

  Future<void> _atomicWriteFile(File target, String content) async {
    final temp = File('${target.path}.tmp');
    try {
      await temp.writeAsString(content, flush: true);
      await temp.rename(target.path);
    } catch (e) {
      AppLog.w(_tag, '写入缓存文件 ${target.path} 失败: $e');
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {
        // 清理临时文件失败忽略。
      }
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

    final resp = await _fallbackHttp
        .get(Uri.parse(officialUrl))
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
    final result = <CcfddlConference>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        final conf = CcfddlConference.fromJson(item);
        if (conf.title.isNotEmpty) result.add(conf);
      } else if (item is Map) {
        final conf = CcfddlConference.fromJson(Map<String, dynamic>.from(item));
        if (conf.title.isNotEmpty) result.add(conf);
      }
    }
    return result;
  }

  /// 解析 `allacc.json` 并按 `conference_key`（无重名时允许回退 `title`）关联到会议。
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
    var validEntries = 0;

    for (final item in decoded) {
      final map = item is Map<String, dynamic>
          ? item
          : (item is Map ? Map<String, dynamic>.from(item) : null);
      if (map == null) continue;
      final rawRates = map['accept_rates'];
      if (rawRates is! List) continue;

      final records = <CcfddlAcceptanceRecord>[];
      for (final r in rawRates) {
        if (r is Map<String, dynamic>) {
          records.add(CcfddlAcceptanceRecord.fromJson(r));
        } else if (r is Map) {
          records.add(
            CcfddlAcceptanceRecord.fromJson(Map<String, dynamic>.from(r)),
          );
        }
      }
      if (records.isEmpty) continue;
      validEntries++;

      final key = (map['conference_key']?.toString() ?? '')
          .trim()
          .toLowerCase();
      final title = (map['title']?.toString() ?? '').trim().toLowerCase();
      if (key.isNotEmpty) {
        byKey[key] = records;
      }
      if (title.isNotEmpty && (titleCounts[title] ?? 0) == 1) {
        byUniqueTitle.putIfAbsent(title, () => records);
      }
    }

    if (validEntries == 0) {
      return (conferences: conferences, accValid: false);
    }

    return (
      conferences: [
        for (final c in conferences)
          c.withAcceptanceRates(
            byKey[c.conferenceKey.toLowerCase()] ??
                ((titleCounts[c.title.toLowerCase()] == 1)
                    ? (byUniqueTitle[c.title.toLowerCase()] ?? const [])
                    : const []),
          ),
      ],
      accValid: true,
    );
  }

  /// 生成单个或多个会议未来截止节点的日历导出载荷（统一复用 [CalendarIcsSerializer] 与 [CalendarEventIdentity]）。
  CalendarExportPayload buildCalendarPayload({
    required List<({CcfddlConference conference, CcfddlEdition edition})> items,
    required DateTime nowUtc,
    String fileBaseName = 'CCFDDL_Deadlines',
  }) {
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
        final kindLabel = switch (m.kind) {
          CcfddlMilestoneKind.abstractDeadline => 'Abstract Deadline',
          CcfddlMilestoneKind.submissionDeadline => 'Submission Deadline',
          CcfddlMilestoneKind.rebuttalDeadline => 'Rebuttal Deadline',
          CcfddlMilestoneKind.decisionDeadline => 'Notification',
        };
        final roundSuffix = edition.timeline.length > 1 ? ' (R${m.round})' : '';
        final title =
            '[CCF-${conf.rank.ccf}] ${conf.title} ${edition.year} $kindLabel$roundSuffix';
        final descLines = <String>[
          conf.description,
          'CCF: ${conf.rank.ccf}'
              '${conf.rank.core != null ? " | CORE: ${conf.rank.core}" : ""}'
              '${conf.rank.thcpl != null ? " | TH-CPL: ${conf.rank.thcpl}" : ""}',
          'Original Deadline: ${m.rawLocalTime} (${m.timezone})',
          if (m.comment != null && m.comment!.isNotEmpty) 'Note: ${m.comment}',
          if (edition.date.isNotEmpty) 'Conference Date: ${edition.date}',
          if (edition.link.isNotEmpty) 'Website: ${edition.link}',
        ];

        events.add(
          CalendarEventPayload(
            start: cstEnd.subtract(const Duration(hours: 1)),
            end: cstEnd,
            title: title,
            location: edition.place,
            description: descLines.join('\n'),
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
