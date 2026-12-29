import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/ccfddl_provider.dart';
import 'package:bugaoshan/third_party/ccfddl/ccfddl_service.dart';
import 'package:bugaoshan/services/github_resource_service.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<Uri> requestedUrls = <Uri>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestedUrls.add(request.url);
    final http.Response response = await _handler(request);
    return http.StreamedResponse(
      Stream<List<int>>.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

class _FailingPersistenceService extends CcfddlService {
  _FailingPersistenceService(SharedPreferences prefs, AppConfigProvider config)
    : super(prefs, GithubResourceService(config));

  @override
  Future<void> saveFavoriteKeys(Set<String> keys) async {
    throw Exception('disk full');
  }

  @override
  Future<void> saveDisplayUtc8(bool value) async {
    throw Exception('disk full');
  }
}

void main() {
  late Directory tempCacheDir;

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempCacheDir = await Directory.systemTemp.createTemp('ccfddl_test_');
  });

  tearDown(() async {
    await getIt.reset();
    if (await tempCacheDir.exists()) {
      await tempCacheDir.delete(recursive: true);
    }
  });

  group('CcfddlTimezoneParser', () {
    test('AoE (UTC-12) 解析与北京时间 (UTC+8) 格式化准确', () {
      final DateTime? utc = CcfddlTimezoneParser.deadlineToUtc(
        '2027-01-15 23:59:59',
        'AoE',
      );
      expect(utc, DateTime.utc(2027, 1, 16, 11, 59, 59));
      expect(CcfddlTimezoneParser.formatUtc8(utc!), '2027-01-16 19:59:59');
    });

    test('支持 UTC / GMT / UTC±0 / CST / UTC±HH(:MM) 偏移', () {
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 12:00:00', 'UTC'),
        DateTime.utc(2027, 6, 1, 12, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 12:00:00', 'GMT'),
        DateTime.utc(2027, 6, 1, 12, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 12:00:00', 'UTC+0'),
        DateTime.utc(2027, 6, 1, 12, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 12:00:00', 'UTC-0'),
        DateTime.utc(2027, 6, 1, 12, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 23:59:59', 'UTC+8'),
        DateTime.utc(2027, 6, 1, 15, 59, 59),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 23:59:59', 'CST'),
        DateTime.utc(2027, 6, 1, 15, 59, 59),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 23:59:59', 'UTC-5'),
        DateTime.utc(2027, 6, 2, 4, 59, 59),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 12:00:00', 'UTC+05:30'),
        DateTime.utc(2027, 6, 1, 6, 30, 0),
      );
    });

    test('支持 PT 北美太平洋时间冬令时 (PST) 与夏令时 (PDT) 及跳变/回拨边界', () {
      // 冬令时 PST = UTC-8
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-01-20 23:59:59', 'PT'),
        DateTime.utc(2027, 1, 21, 7, 59, 59),
      );
      // 夏令时 PDT = UTC-7
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-05-15 23:59:59', 'PT'),
        DateTime.utc(2027, 5, 16, 6, 59, 59),
      );
      // 2027-03-14 春季跳变：02:00-02:59 不存在 -> null
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-03-14 01:59:59', 'PT'),
        DateTime.utc(2027, 3, 14, 9, 59, 59),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-03-14 02:30:00', 'PT'),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-03-14 03:00:00', 'PT'),
        DateTime.utc(2027, 3, 14, 10, 0, 0),
      );
      // 2027-11-07 秋季回拨：01:00-01:59 重复歧义 -> null（对齐官方 catalog.js）
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-11-07 00:59:59', 'PT'),
        DateTime.utc(2027, 11, 7, 7, 59, 59),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-11-07 01:30:00', 'PT'),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-11-07 02:00:00', 'PT'),
        DateTime.utc(2027, 11, 7, 10, 0, 0),
      );
    });

    test('拒绝 TBD 与非法日历日期（如平年 2 月 29 日、2 月 30 日）', () {
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-02-29 23:59:59', 'UTC'),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2028-02-30 23:59:59', 'UTC'),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2028-02-29 23:59:59', 'UTC'),
        DateTime.utc(2028, 2, 29, 23, 59, 59),
      );
      expect(CcfddlTimezoneParser.deadlineToUtc('TBD', 'AoE'), isNull);
      expect(CcfddlTimezoneParser.deadlineToUtc('', 'AoE'), isNull);
      expect(CcfddlTimezoneParser.deadlineToUtc(null, 'AoE'), isNull);
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-06-01 12:00:00', 'UTC+5:99'),
        isNull,
      );
    });

    test('支持常见 IANA 时区、夏令时切换与 Etc/GMT 反向偏移', () {
      // America/New_York：冬令时 EST (UTC-5) / 夏令时 EDT (UTC-4)
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-01-20 23:59:59',
          'America/New_York',
        ),
        DateTime.utc(2027, 1, 21, 4, 59, 59),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-05-15 23:59:59',
          'America/New_York',
        ),
        DateTime.utc(2027, 5, 16, 3, 59, 59),
      );
      // 2027-03-14 春季 02:00 -> 03:00：02:30 不存在
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-03-14 02:30:00',
          'America/New_York',
        ),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-03-14 01:59:59',
          'America/New_York',
        ),
        DateTime.utc(2027, 3, 14, 6, 59, 59),
      );
      // 2027-11-07 秋季 02:00 -> 01:00：01:30 歧义
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-11-07 01:30:00',
          'America/New_York',
        ),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-11-07 02:00:00',
          'America/New_York',
        ),
        DateTime.utc(2027, 11, 7, 7, 0, 0),
      );

      // CET：冬季 UTC+1 / 夏季 UTC+2，最后周日切换
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-01-15 12:00:00', 'CET'),
        DateTime.utc(2027, 1, 15, 11, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-07-15 12:00:00', 'CET'),
        DateTime.utc(2027, 7, 15, 10, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-03-28 02:30:00', 'CET'),
        isNull,
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-10-31 02:30:00', 'CET'),
        isNull,
      );

      // 固定偏移 IANA 时区与 GMT±X
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-05-15 12:00:00', 'Asia/Tokyo'),
        DateTime.utc(2027, 5, 15, 3, 0, 0),
      );
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-05-15 12:00:00', 'GMT+8'),
        DateTime.utc(2027, 5, 15, 4, 0, 0),
      );
      // IANA Etc/GMT+5 实为 UTC-5
      expect(
        CcfddlTimezoneParser.deadlineToUtc('2027-05-15 12:00:00', 'Etc/GMT+5'),
        DateTime.utc(2027, 5, 15, 17, 0, 0),
      );
      // 澳新南半球夏令时：2027-01 为 AEDT (UTC+11)
      expect(
        CcfddlTimezoneParser.deadlineToUtc(
          '2027-01-15 12:00:00',
          'Australia/Sydney',
        ),
        DateTime.utc(2027, 1, 15, 1, 0, 0),
      );
    });

    test('未知时区区分为 unresolved 而非伪装成 TBD', () {
      final CcfddlEdition edition = CcfddlEdition.fromJson(<String, dynamic>{
        'year': 2027,
        'id': 'euro27',
        'link': 'https://example.org/',
        'timezone': 'Mars/Olympus',
        'place': 'Olympus Mons',
        'date': 'May 2027',
        'timeline': <Map<String, dynamic>>[
          <String, dynamic>{'deadline': '2027-05-15 23:59:59'},
          <String, dynamic>{'deadline': 'TBD'},
        ],
      });
      expect(edition.milestones, hasLength(2));
      expect(edition.milestones[0].utcTime, isNull);
      expect(edition.milestones[0].isTbd, isFalse);
      expect(edition.milestones[0].isUnresolved, isTrue);
      expect(edition.unresolvedSubmission, same(edition.milestones.first));
      expect(edition.nextUpcomingSubmission(DateTime.utc(2026)), isNull);
      expect(edition.milestones[1].isTbd, isTrue);
      expect(edition.milestones[1].isUnresolved, isFalse);
    });
  });

  group('CcfddlService & CcfddlProvider', () {
    const String sampleAllConf = '''
[
  {
    "conference_key": "AI/neurips",
    "title": "NeurIPS",
    "description": "Annual Conference on Neural Information Processing Systems",
    "sub": "AI",
    "rank": {"ccf": "A", "core": "A*", "thcpl": "A"},
    "dblp": "neurips",
    "confs": [
      {
        "year": 2027,
        "id": "neurips27",
        "link": "https://neurips.cc/",
        "timezone": "AoE",
        "place": "中国·北京, 国家会议中心",
        "date": "Dec 5-11, 2027",
        "timeline": [
          {
            "abstract_deadline": "2027-05-10 23:59:59",
            "deadline": "2027-05-15 23:59:59",
            "comment": "主会投稿轮次"
          }
        ]
      }
    ]
  },
  {
    "conference_key": "SE/fse",
    "title": "FSE",
    "description": "ACM International Conference on the Foundations of Software Engineering",
    "sub": "SE",
    "rank": {"ccf": "A", "core": "A*"},
    "dblp": "sigsoft",
    "confs": [
      {
        "year": 2027,
        "id": "fse27",
        "link": "https://conf.researchr.org/home/fse-2027",
        "timezone": "AoE",
        "place": "Montreal, Canada",
        "date": "July 2027",
        "timeline": [
          {"deadline": "2027-01-20 23:59:59"}
        ]
      }
    ]
  },
  {
    "conference_key": "SC/fse",
    "title": "FSE",
    "description": "Fast Software Encryption",
    "sub": "SC",
    "rank": {"ccf": "B"},
    "dblp": "fse",
    "confs": [
      {
        "year": 2027,
        "id": "fse-iacr-27",
        "link": "https://fse.iacr.org/",
        "timezone": "UTC",
        "place": "Tokyo, Japan",
        "date": "March 2027",
        "timeline": [
          {"deadline": "TBD"}
        ]
      }
    ]
  }
]
''';

    const String sampleAllAcc = '''
[
  {
    "conference_key": "SE/fse",
    "title": "FSE",
    "accept_rates": [
      {"year": 2026, "submitted": 500, "accepted": 100, "rate": 0.2, "str": "20.0%(100/500 26')"}
    ]
  },
  {
    "title": "FSE",
    "accept_rates": [
      {"year": 2025, "submitted": 400, "accepted": 80, "rate": 0.2}
    ]
  },
  {
    "title": "NeurIPS",
    "accept_rates": [
      {"year": 2026, "submitted": 15000, "accepted": 3750, "rate": 0.25}
    ]
  }
]
''';

    Future<AppConfigProvider> createAppConfig(SharedPreferences prefs) async {
      final AppConfigProvider config = AppConfigProvider(prefs);
      await config.init();
      config.useGithubProxy.value = false;
      return config;
    }

    test('会议和录用率只写入文件缓存，重新创建服务后仍可离线读取', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);

      final _FakeHttpClient githubClient = _FakeHttpClient((
        http.BaseRequest req,
      ) async {
        final String body = req.url.toString().contains('allconf.json')
            ? sampleAllConf
            : sampleAllAcc;
        return http.Response.bytes(
          utf8.encode(body),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final _FakeHttpClient fallbackClient = _FakeHttpClient(
        (http.BaseRequest _) async => http.Response('unexpected', 500),
      );

      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: githubClient),
        fallbackClient: fallbackClient,
        cacheDirectoryProvider: () async => tempCacheDir,
      );

      final List<CcfddlConference> confs = await service
          .fetchRemoteConferences();
      expect(confs, hasLength(3));
      expect(fallbackClient.requestedUrls, isEmpty);
      expect(confs.first.editions.first.place, '中国·北京, 国家会议中心');
      expect(confs.first.editions.first.milestones.first.comment, '主会投稿轮次');

      expect(prefs.getKeys().where((key) => key.startsWith('ccfddl_')), [
        CcfddlService.cacheTimestampKey,
      ]);
      final restored = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: githubClient),
        cacheDirectoryProvider: () async => tempCacheDir,
      );
      final cached = await restored.loadCachedConferences();
      expect(cached, hasLength(3));
      expect(cached!.first.latestAcceptance?.ratePercent, 25);
      expect(githubClient.requestedUrls, hasLength(2));
    });

    test('文件缓存不可用时仍展示远程数据，服务不额外保留原始 JSON', () async {
      final prefs = await SharedPreferences.getInstance();
      final config = await createAppConfig(prefs);
      final client = _FakeHttpClient(
        (req) async => http.Response.bytes(
          utf8.encode(
            req.url.path.endsWith('allconf.json')
                ? sampleAllConf
                : sampleAllAcc,
          ),
          200,
        ),
      );
      final service = CcfddlService(
        prefs,
        GithubResourceService(config, client: client),
        cacheDirectoryProvider: () async => null,
      );
      final provider = CcfddlProvider(service);
      addTearDown(provider.dispose);
      await provider.ensureLoaded();
      expect(provider.conferences, hasLength(3));
      expect(await service.loadCachedConferences(), isNull);
      expect(service.lastUpdated, isNull);
    });

    test('GitHub 源失败时自动回退 ccfddl.com 官方数据源，且录用率异常不阻断主列表', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);

      final _FakeHttpClient githubClient = _FakeHttpClient(
        (http.BaseRequest _) async => http.Response('down', 503),
      );
      final _FakeHttpClient fallbackClient = _FakeHttpClient((
        http.BaseRequest req,
      ) async {
        if (req.url.toString() == CcfddlService.officialConfUrl) {
          return http.Response.bytes(utf8.encode(sampleAllConf), 200);
        }
        return http.Response('acc down', 500);
      });

      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: githubClient),
        fallbackClient: fallbackClient,
        cacheDirectoryProvider: () async => tempCacheDir,
      );

      final List<CcfddlConference> confs = await service
          .fetchRemoteConferences();
      expect(confs, hasLength(3));
      expect(await service.loadCachedConferences(), hasLength(3));
    });

    test('GitHub 以 200 返回错误正文时回退官网，仅写入通过校验的目录', () async {
      final prefs = await SharedPreferences.getInstance();
      final config = await createAppConfig(prefs);
      var githubBody = '';
      var officialBody = sampleAllConf;
      final github = _FakeHttpClient(
        (req) async => http.Response.bytes(
          utf8.encode(
            req.url.path.endsWith('allconf.json') ? githubBody : sampleAllAcc,
          ),
          200,
        ),
      );
      final official = _FakeHttpClient(
        (_) async => http.Response.bytes(utf8.encode(officialBody), 200),
      );
      final service = CcfddlService(
        prefs,
        GithubResourceService(config, client: github),
        fallbackClient: official,
        cacheDirectoryProvider: () async => tempCacheDir,
      );
      final updated = DateTime.utc(2026, 12, 18);
      for (final invalid in [
        '<html>Bad gateway</html>',
        '{broken',
        '{}',
        '[]',
        '[{}]',
      ]) {
        githubBody = invalid;
        official.requestedUrls.clear();
        final confs = await service.fetchRemoteConferences(now: updated);
        expect(official.requestedUrls, [
          Uri.parse(CcfddlService.officialConfUrl),
        ]);
        expect(confs, hasLength(3));
        expect(confs.first.latestAcceptance?.ratePercent, 25);
      }
      // 备用源也损坏时不能重复重试、改写旧目录或延长缓存有效期。
      officialBody = '[]';
      official.requestedUrls.clear();
      await expectLater(
        service.fetchRemoteConferences(
          now: updated.add(const Duration(days: 1)),
        ),
        throwsFormatException,
      );
      expect(official.requestedUrls, hasLength(1));
      expect(service.lastUpdated?.toUtc(), updated);
      expect(
        await File('${tempCacheDir.path}/ccfddl/allconf.json').readAsString(),
        sampleAllConf,
      );
    });

    test('TBD 在会议原时区的开幕时刻移除，缺失开幕时间时按年份兜底', () async {
      final prefs = await SharedPreferences.getInstance();
      final config = await createAppConfig(prefs);
      final confJson = jsonEncode([
        for (final opening in ['2027-05-01 08:00:00', null])
          {
            'title': opening == null ? 'Unknown' : 'Known',
            'confs': [
              {
                'year': 2027,
                'timezone': 'UTC+8',
                'opening': opening,
                'timeline': [
                  {'deadline': 'TBD'},
                ],
              },
            ],
          },
      ]);
      final github = _FakeHttpClient(
        (req) async => http.Response(
          req.url.path.endsWith('allconf.json') ? confJson : '[]',
          200,
        ),
      );
      final service = CcfddlService(
        prefs,
        GithubResourceService(config, client: github),
        cacheDirectoryProvider: () async => tempCacheDir,
      );
      final provider = CcfddlProvider(service);
      addTearDown(provider.dispose);
      await provider.ensureLoaded();
      provider.setFilter(const CcfddlFilter(includeTbdInUpcoming: true));
      final opening = DateTime.utc(2027, 5, 1);
      final before = opening.subtract(const Duration(seconds: 1));
      expect(provider.upcomingItems(now: before), hasLength(2));
      expect(provider.nextListChange(before), opening);
      expect(
        provider.upcomingItems(now: opening).single.conference.title,
        'Unknown',
      );
      expect(provider.nextListChange(opening), DateTime.utc(2028));
      expect(provider.upcomingItems(now: DateTime.utc(2028)), isEmpty);
    });

    test('SharedPreferences 配置项容错读取（兼容损坏类型与浮点时间戳）', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        CcfddlService.cacheTimestampKey: 1734480000000.0,
        CcfddlService.displayUtc8Key: 'corrupted_not_bool',
        CcfddlService.favoritesKey: 12345,
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(
          appConfig,
          client: _FakeHttpClient(
            (http.BaseRequest _) async => http.Response('', 200),
          ),
        ),
      );

      expect(
        service.lastUpdated,
        DateTime.fromMillisecondsSinceEpoch(1734480000000),
      );
      expect(service.loadDisplayUtc8(), isTrue);
      expect(service.loadFavoriteKeys(), isEmpty);
    });

    test('同名会议 FSE 按 conference_key 精确关联录用率，不串扰 title-only 记录', () {
      final List<CcfddlConference> confs = CcfddlService.parseConferencesJson(
        sampleAllConf,
      );
      final List<CcfddlConference> attached =
          CcfddlService.attachAcceptanceJson(confs, sampleAllAcc);

      final CcfddlConference seFse = attached.firstWhere(
        (CcfddlConference c) => c.conferenceKey == 'SE/fse',
      );
      final CcfddlConference scFse = attached.firstWhere(
        (CcfddlConference c) => c.conferenceKey == 'SC/fse',
      );
      final CcfddlConference neurips = attached.firstWhere(
        (CcfddlConference c) => c.conferenceKey == 'AI/neurips',
      );

      expect(seFse.acceptanceRates, hasLength(1));
      expect(seFse.acceptanceRates.first.year, 2026);
      expect(scFse.acceptanceRates, isEmpty);
      expect(neurips.acceptanceRates, hasLength(1));
      expect(neurips.acceptanceRates.first.ratePercent, 25.0);
    });

    test('生成符合 RFC 5545 的 ICS 日历载荷并复用统一 UID 与转义逻辑', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(
          appConfig,
          client: _FakeHttpClient(
            (http.BaseRequest _) async => http.Response('', 200),
          ),
        ),
      );

      final List<CcfddlConference> confs = CcfddlService.parseConferencesJson(
        sampleAllConf,
      );
      final CcfddlConference neurips = confs.first;
      final payload = service.buildCalendarPayload(
        items: <({CcfddlConference conference, CcfddlEdition edition})>[
          (conference: neurips, edition: neurips.editions.first),
        ],
        nowUtc: DateTime.utc(2026, 12, 18),
        fileBaseName: 'NeurIPS_2027',
      );

      expect(payload.fileName, 'NeurIPS_2027.ics');
      expect(payload.events, hasLength(2)); // abstract + submission
      expect(payload.icsContent, contains('BEGIN:VCALENDAR'));
      expect(
        payload.icsContent,
        contains('PRODID:-//Bugaoshan//CCFDDL Deadlines//EN'),
      );
      expect(payload.icsContent, contains('TZID=Asia/Shanghai'));
      // 2027-05-15 23:59:59 AoE -> 2027-05-16 19:59:59 UTC+8，提前 1h 为 18:59:59
      expect(
        payload.icsContent,
        contains('DTSTART;TZID=Asia/Shanghai:20270516T185959'),
      );
      expect(
        payload.icsContent,
        contains('DTEND;TZID=Asia/Shanghai:20270516T195959'),
      );
      expect(
        payload.icsContent,
        contains('UID:ccfddl-ai-neurips-2027-deadline-r1@bugaoshan'),
      );
      expect(payload.icsContent, contains(r'LOCATION:中国·北京\, 国家会议中心'));
      expect(payload.icsContent, contains('BEGIN:VALARM'));
      expect(payload.icsContent, contains('TRIGGER:PT0S'));
      expect(payload.icsContent, contains('END:VALARM'));
      expect(payload.events.last['start'], containsPair('second', 59));
      expect(payload.events.last['end'], containsPair('second', 59));
      expect(payload.events.last['alarmMinutesBefore'], 0);
    });

    test('多轮投稿按字段顺序保留轮次、备注与日历事件标识', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = CcfddlService(
        prefs,
        GithubResourceService(await createAppConfig(prefs)),
      );
      final conf = CcfddlConference.fromJson({
        'title': 'Example',
        'sub': 'AI',
        'confs': [
          {
            'year': 2027,
            'timezone': 'UTC',
            'timeline': [
              {'deadline': '2027-01-01 10:00:00', 'comment': 'First'},
              {
                'abstract_deadline': '2027-03-01 10:00:00',
                'deadline': '2027-03-07 10:00:00',
                'rebuttal_deadline': '2027-04-01 10:00:00',
                'decision_deadline': '2027-05-01 10:00:00',
                'comment': 'Second',
              },
            ],
          },
        ],
      });
      final edition = conf.editions.single;
      expect(edition.roundCount, 2);
      expect(edition.milestones.first.comment, 'First');
      final second = edition.milestones.where((m) => m.round == 2);
      expect(second.map((m) => m.kind), CcfddlMilestoneKind.values);
      expect(second.map((m) => m.comment), everyElement('Second'));
      final payload = service.buildCalendarPayload(
        items: [(conference: conf, edition: edition)],
        nowUtc: DateTime.utc(2027, 2),
      );
      expect(payload.events, hasLength(4));
      expect(
        payload.events.first['uid'],
        'ccfddl-ai-example-2027-abstract_deadline-r2@bugaoshan',
      );
      expect(payload.events.last['title'], contains('(R2)'));
    });

    test('北京时间导出的起止分量不经过设备本地夏令时换算', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = CcfddlService(
        prefs,
        GithubResourceService(await createAppConfig(prefs)),
      );
      // 在 TZ=America/Los_Angeles 下运行时，02:30 落在本地春季跳时的缺口内。
      final conf = CcfddlConference.fromJson({
        'title': 'DST',
        'confs': [
          {
            'year': 2027,
            'timezone': 'UTC+8',
            'timeline': [
              {'deadline': '2027-03-14 02:30:59'},
            ],
          },
        ],
      });
      final payload = service.buildCalendarPayload(
        items: [(conference: conf, edition: conf.editions.single)],
        nowUtc: DateTime.utc(2027),
      );
      expect(
        payload.icsContent,
        contains('DTSTART;TZID=Asia/Shanghai:20270314T013059'),
      );
      expect(
        payload.icsContent,
        contains('DTEND;TZID=Asia/Shanghai:20270314T023059'),
      );
      expect(payload.events.single['start'], containsPair('hour', 1));
      expect(payload.events.single['end'], containsPair('hour', 2));
    });

    test('CcfddlProvider 支持并发刷新合并、多维筛选、紧迫度排序与收藏持久化', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final Completer<void> gate = Completer<void>();
      int confRequests = 0;

      final _FakeHttpClient githubClient = _FakeHttpClient((
        http.BaseRequest req,
      ) async {
        await gate.future;
        final bool isConf = req.url.toString().contains('allconf.json');
        if (isConf) confRequests++;
        return http.Response.bytes(
          utf8.encode(isConf ? sampleAllConf : sampleAllAcc),
          200,
        );
      });

      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: githubClient),
        cacheDirectoryProvider: () async => tempCacheDir,
      );
      final CcfddlProvider provider = CcfddlProvider(service);

      // 并发发起静默刷新与手动刷新，应当合并为单次底层请求且双双返回 true
      final Future<bool> r1 = provider.refresh(silent: true);
      final Future<bool> r2 = provider.refresh();
      gate.complete();
      expect(await Future.wait(<Future<bool>>[r1, r2]), <bool>[true, true]);
      expect(confRequests, 1);

      // 即将截稿默认不含 TBD，且 FSE (2027-01-20) 排在 NeurIPS (2027-05-10) 前面
      final List<CcfddlListItem> upcoming = provider.upcomingItems(
        now: DateTime.utc(2026, 12, 18),
      );
      expect(
        upcoming.map((CcfddlListItem e) => e.conference.conferenceKey),
        <String>['SE/fse', 'AI/neurips'],
      );

      // 开启 includeTbdInUpcoming 后 SC/fse 排在末尾
      provider.setFilter(const CcfddlFilter(includeTbdInUpcoming: true));
      expect(
        provider
            .upcomingItems(now: DateTime.utc(2026, 12, 18))
            .map((CcfddlListItem e) => e.conference.conferenceKey),
        <String>['SE/fse', 'AI/neurips', 'SC/fse'],
      );

      // 按 CORE=N 筛选能命中未声明 core 字段的 SC/fse
      provider.setFilter(const CcfddlFilter(coreRanks: <String>{'N'}));
      expect(
        provider.allItems().map((item) => item.conference.conferenceKey),
        <String>['SC/fse'],
      );

      // 中文领域搜索通过预计算 searchIndexText 命中 AI/neurips
      provider.clearFilters();
      provider.setSearchQuery('人工智能');
      expect(
        provider.allItems().map((item) => item.conference.conferenceKey),
        <String>['AI/neurips'],
      );
      provider.clearFilters();

      // 收藏持久化，且收藏列表与导出不受当前搜索/筛选条件过滤
      await provider.toggleFavorite('AI/neurips');
      expect(provider.isFavorite('AI/neurips'), isTrue);
      provider.setFilter(const CcfddlFilter(categories: <String>{'SE'}));
      provider.setSearchQuery('FSE');
      expect(
        provider
            .favoriteItems(now: DateTime.utc(2026, 12, 18))
            .map((e) => e.conference.conferenceKey),
        <String>['AI/neurips'],
      );
      provider.clearFilters();
      final CcfddlProvider restored = CcfddlProvider(service);
      expect(restored.isFavorite('AI/neurips'), isTrue);
    });

    test('录用率忽略无效记录，保留零录用率和按篇数计算的比例', () {
      final confs = CcfddlService.parseConferencesJson(sampleAllConf);
      final attached = CcfddlService.attachAcceptanceJson(confs, '''
        [{"conference_key":"AI/neurips","accept_rates":[
          {}, {"rate":0.5}, {"year":2027, "rate":1.5},
          {"year":2026, "rate":0}, {"year":2025, "submitted":100, "accepted":20}
        ]}]
      ''');
      expect(attached.first.acceptanceRates.map((r) => r.ratePercent), [0, 20]);
    });

    test('录用率无效或无法匹配时，刷新和离线重读均沿用有效缓存', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      var accBody = sampleAllAcc;

      final _FakeHttpClient githubClient = _FakeHttpClient((req) async {
        if (req.url.toString().contains('allconf.json')) {
          return http.Response.bytes(utf8.encode(sampleAllConf), 200);
        }
        return http.Response.bytes(utf8.encode(accBody), 200);
      });

      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: githubClient),
        cacheDirectoryProvider: () async => tempCacheDir,
      );

      final first = await service.fetchRemoteConferences();
      final cache = File('${tempCacheDir.path}/ccfddl/allacc.json');
      expect(first.first.latestAcceptance?.ratePercent, 25);
      expect(await cache.readAsString(), sampleAllAcc);
      for (final invalid in [
        '<html><body>404 Not Found</body></html>',
        '[]',
        '[{"conference_key":"AI/neurips","accept_rates":[{}]}]',
        '[{"conference_key":"AI/neurips","accept_rates":[{"year":2026}]}]',
        '[{"conference_key":"DB/unrelated","accept_rates":[{"year":2026,"rate":0.5}]}]',
        '[{"conference_key":"DB/unrelated","title":"NeurIPS","accept_rates":[{"year":2026,"rate":0.5}]}]',
      ]) {
        accBody = invalid;
        final refreshed = await service.fetchRemoteConferences();
        final offline = await service.loadCachedConferences();
        expect(
          refreshed.first.latestAcceptance?.ratePercent,
          25,
          reason: invalid,
        );
        expect(
          offline?.first.latestAcceptance?.ratePercent,
          25,
          reason: invalid,
        );
        expect(await cache.readAsString(), sampleAllAcc, reason: invalid);
      }
    });

    test('后台解析与同步解析的录用率关联结果一致', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final _FakeHttpClient githubClient = _FakeHttpClient((req) async {
        final String body = req.url.toString().contains('allconf.json')
            ? sampleAllConf
            : sampleAllAcc;
        return http.Response.bytes(utf8.encode(body), 200);
      });

      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: githubClient),
        cacheDirectoryProvider: () async => tempCacheDir,
      );

      final List<CcfddlConference> isolateConfs = await service
          .fetchRemoteConferences();
      final List<CcfddlConference> syncConfs =
          CcfddlService.attachAcceptanceJson(
            CcfddlService.parseConferencesJson(sampleAllConf),
            sampleAllAcc,
          );

      expect(isolateConfs.length, syncConfs.length);
      for (int i = 0; i < syncConfs.length; i++) {
        expect(isolateConfs[i].conferenceKey, syncConfs[i].conferenceKey);
        expect(isolateConfs[i].title, syncConfs[i].title);
        expect(
          isolateConfs[i].acceptanceRates.length,
          syncConfs[i].acceptanceRates.length,
        );
      }
    });

    test('双源齐失败时不改写已有缓存、空态落 networkError 且非空态保留已有数据', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final File confFile = File('${tempCacheDir.path}/ccfddl/allconf.json');
      await confFile.parent.create(recursive: true);
      await confFile.writeAsString(sampleAllConf);

      final _FakeHttpClient failClient = _FakeHttpClient(
        (_) async => http.Response('err', 503),
      );
      final CcfddlService failService = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: failClient),
        fallbackClient: failClient,
        cacheDirectoryProvider: () async => tempCacheDir,
      );

      await expectLater(failService.fetchRemoteConferences(), throwsException);
      expect(await confFile.readAsString(), sampleAllConf);

      // 空态 Provider 刷新失败 -> networkError
      final CcfddlProvider emptyProvider = CcfddlProvider(failService);
      expect(await emptyProvider.refresh(), isFalse);
      expect(emptyProvider.error, LoadErrorType.networkError);

      // 已有缓存的 Provider 刷新失败 -> 保留已有数据且不切错误页
      final CcfddlProvider cachedProvider = CcfddlProvider(failService);
      await cachedProvider.ensureLoaded();
      expect(cachedProvider.conferences, hasLength(3));
      expect(await cachedProvider.refresh(), isFalse);
      expect(cachedProvider.conferences, hasLength(3));
      expect(cachedProvider.error, isNull);
    });

    test('损坏的缓存返回 null 并清理文件，缺失时同样返回 null', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final _FakeHttpClient dummyClient = _FakeHttpClient(
        (_) async => http.Response('', 500),
      );
      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: dummyClient),
        cacheDirectoryProvider: () async => tempCacheDir,
      );

      // 损坏的 allconf.json -> loadCachedConferences 安全返回 null 并删除坏文件
      final File confFile = File('${tempCacheDir.path}/ccfddl/allconf.json');
      await confFile.parent.create(recursive: true);
      await confFile.writeAsString('{broken json');
      expect(await service.loadCachedConferences(), isNull);
      expect(await confFile.exists(), isFalse);

      expect(await service.loadCachedConferences(), isNull);
    });

    test('偏好持久化失败时回滚收藏与时区状态并记录日志', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final service = _FailingPersistenceService(prefs, appConfig);
      final provider = CcfddlProvider(service);
      addTearDown(provider.dispose);

      await provider.toggleFavorite('AI/neurips');
      expect(provider.isFavorite('AI/neurips'), isFalse);
      expect(provider.hasFavorites, isFalse);

      await provider.setDisplayUtc8(false);
      expect(provider.displayUtc8, isTrue);
    });

    test('日历导出支持传入本地化文案并保持默认英文标签', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = CcfddlService(
        prefs,
        GithubResourceService(await createAppConfig(prefs)),
      );
      final List<CcfddlConference> confs = CcfddlService.parseConferencesJson(
        sampleAllConf,
      );
      final CcfddlConference neurips = confs.first;
      final item = (conference: neurips, edition: neurips.editions.first);
      final english = service.buildCalendarPayload(
        items: [item],
        nowUtc: DateTime.utc(2026, 12, 18),
      );
      expect(
        english.icsContent,
        contains('SUMMARY:[CCF-A] NeurIPS 2027 Abstract Deadline'),
      );

      final localized = service.buildCalendarPayload(
        items: [item],
        nowUtc: DateTime.utc(2026, 12, 18),
        labels: CcfddlCalendarLabels(
          abstractDeadline: '摘要截稿',
          submissionDeadline: '全文截稿',
          rebuttalDeadline: 'Rebuttal 截止',
          notification: '录用通知',
          originalDeadline: (value) => '原截止时间：$value',
          note: (value) => '备注：$value',
          conferenceDate: (value) => '会议日期：$value',
          website: (value) => '官网：$value',
        ),
      );
      expect(localized.icsContent, contains('摘要截稿'));
      expect(localized.icsContent, contains('原截止时间：'));
      expect(localized.icsContent, contains('官网：'));
    });

    test('CcfddlProvider 在刷新进行中被 dispose 后不抛异常', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AppConfigProvider appConfig = await createAppConfig(prefs);
      final Completer<void> gate = Completer<void>();
      final _FakeHttpClient slowClient = _FakeHttpClient((req) async {
        await gate.future;
        final String body = req.url.toString().contains('allconf.json')
            ? sampleAllConf
            : sampleAllAcc;
        return http.Response.bytes(utf8.encode(body), 200);
      });
      final CcfddlService service = CcfddlService(
        prefs,
        GithubResourceService(appConfig, client: slowClient),
        cacheDirectoryProvider: () async => tempCacheDir,
      );
      final CcfddlProvider provider = CcfddlProvider(service);

      final Future<bool> pending = provider.refresh();
      provider.dispose();
      gate.complete();
      expect(await pending, isFalse);
    });
  });
}
