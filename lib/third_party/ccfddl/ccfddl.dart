import 'package:bugaoshan/utils/beijing_time.dart';
import 'package:bugaoshan/utils/json_utils.dart';

/// CCF 10 大领域分类定义（对齐 ccfddl 官方 catalog.js / types.yml）。
enum CcfddlCategory {
  ai('AI', '人工智能', 'Artificial Intelligence'),
  db('DB', '数据库/数据挖掘/内容检索', 'Databases, Data Mining & IR'),
  se('SE', '软件工程/系统软件/程序设计语言', 'Software Engineering & Systems'),
  sc('SC', '网络与信息安全', 'Network & System Security'),
  nw('NW', '计算机网络', 'Computer Networks'),
  ds('DS', '计算机体系结构/并行与分布计算/存储系统', 'Architecture, Parallel & Storage'),
  cg('CG', '计算机图形学与多媒体', 'Computer Graphics & Multimedia'),
  ct('CT', '计算机科学理论', 'Computing Theory'),
  hi('HI', '人机交互与普适计算', 'HCI & Ubiquitous Computing'),
  mx('MX', '交叉/综合/新兴', 'Interdisciplinary & Emerging');

  final String code;
  final String nameZh;
  final String nameEn;

  const CcfddlCategory(this.code, this.nameZh, this.nameEn);

  static CcfddlCategory? fromCode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final upper = raw.trim().toUpperCase();
    for (final item in CcfddlCategory.values) {
      if (item.code == upper) return item;
    }
    return null;
  }
}

/// 截止节点类型（对齐 ccfddl DEADLINE_FIELDS）。
enum CcfddlMilestoneKind {
  abstractDeadline('abstract_deadline'),
  submissionDeadline('deadline'),
  rebuttalDeadline('rebuttal_deadline'),
  decisionDeadline('decision_deadline');

  final String fieldName;
  const CcfddlMilestoneKind(this.fieldName);
}

/// 会议等级信息（CCF / CORE / TH-CPL）。
class CcfddlRank {
  final String ccf;
  final String? core;
  final String? thcpl;

  const CcfddlRank({required this.ccf, this.core, this.thcpl});

  factory CcfddlRank.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CcfddlRank(ccf: 'N');
    final rawCcf = safeString(json['ccf'], fallback: 'N').trim().toUpperCase();
    final rawCore = safeString(json['core']).trim().toUpperCase();
    final rawThcpl = safeString(json['thcpl']).trim().toUpperCase();
    return CcfddlRank(
      ccf: rawCcf.isEmpty ? 'N' : rawCcf,
      core: rawCore.isEmpty ? null : rawCore,
      thcpl: rawThcpl.isEmpty ? null : rawThcpl,
    );
  }

  /// 对齐官方 matchesFilters：未评级或空值统一视作 'N'。
  bool matchesCcf(Set<String> selected) =>
      selected.isEmpty || selected.contains(ccf.toUpperCase());

  bool matchesCore(Set<String> selected) =>
      selected.isEmpty || selected.contains((core ?? 'N').toUpperCase());

  bool matchesThcpl(Set<String> selected) =>
      selected.isEmpty || selected.contains((thcpl ?? 'N').toUpperCase());
}

/// 解析后的具体时间节点（含原时区字符串与精确 UTC 时间戳）。
class CcfddlMilestone {
  final CcfddlMilestoneKind kind;
  final int round;
  final String rawLocalTime;
  final String timezone;
  final DateTime? utcTime;
  final String? comment;

  const CcfddlMilestone({
    required this.kind,
    required this.round,
    required this.rawLocalTime,
    required this.timezone,
    required this.utcTime,
    this.comment,
  });

  bool get isTbd => rawLocalTime.trim().toUpperCase() == 'TBD';

  bool get isSubmission =>
      kind == CcfddlMilestoneKind.abstractDeadline ||
      kind == CcfddlMilestoneKind.submissionDeadline;

  /// 非 TBD 但因时区未支持或夏令时边界等原因未能解析出精确 UTC 时间。
  bool get isUnresolved => !isTbd && utcTime == null;
}

/// 单届会议信息（如 NeurIPS 2026 / SIGMOD 2027）。
///
/// 构造时一次性解析并冻结 [milestones]，避免列表滚动、搜索和倒计时跳秒时
/// 重复跑正则与时区换算。
class CcfddlEdition {
  final int year;
  final String link;
  final String date;
  final String place;
  final String timezone;
  final DateTime? openingUtc;
  final int roundCount;
  final List<CcfddlMilestone> milestones;

  const CcfddlEdition._({
    required this.year,
    required this.link,
    required this.date,
    required this.place,
    required this.timezone,
    required this.openingUtc,
    required this.roundCount,
    required this.milestones,
  });

  factory CcfddlEdition.fromJson(Map<String, dynamic> json) {
    final timezone = safeString(json['timezone'], fallback: 'AoE').trim();
    final milestones = <CcfddlMilestone>[];
    final timeline = json['timeline'];
    var round = 0;
    if (timeline is List) {
      for (final entry in timeline.whereType<Map<String, dynamic>>()) {
        round++;
        final comment = safeString(entry['comment']).trim();
        for (final kind in CcfddlMilestoneKind.values) {
          final raw = safeString(
            entry[kind.fieldName],
            fallback: kind == CcfddlMilestoneKind.submissionDeadline
                ? 'TBD'
                : '',
          ).trim();
          if (raw.isEmpty) continue;
          milestones.add(
            CcfddlMilestone(
              kind: kind,
              round: round,
              rawLocalTime: raw,
              timezone: timezone,
              utcTime: CcfddlTimezoneParser.deadlineToUtc(raw, timezone),
              comment: comment.isEmpty ? null : comment,
            ),
          );
        }
      }
    }
    return CcfddlEdition._(
      year: safeInt(json['year']),
      link: safeString(json['link']).trim(),
      date: safeString(json['date'], fallback: 'TBD').trim(),
      place: safeString(json['place'], fallback: 'TBD').trim(),
      timezone: timezone,
      openingUtc: CcfddlTimezoneParser.deadlineToUtc(
        safeString(json['opening']),
        timezone,
      ),
      roundCount: round,
      milestones: List.unmodifiable(milestones),
    );
  }

  /// 仅用于展示原始时间，不参与倒计时、排序或日历导出。
  CcfddlMilestone? get unresolvedSubmission =>
      milestones.where((m) => m.isSubmission && m.isUnresolved).firstOrNull;

  /// 最近一个带确定时间的投稿节点（可能已截止），用于已结束会议的列表展示。
  CcfddlMilestone? get latestSubmission {
    CcfddlMilestone? latest;
    for (final m in milestones) {
      if (!m.isSubmission) continue;
      final utc = m.utcTime;
      if (utc == null) continue;
      if (latest == null || utc.isAfter(latest.utcTime!)) latest = m;
    }
    return latest;
  }

  /// 获取距离 [nowUtc] 最近的未来投稿/摘要截止节点。
  CcfddlMilestone? nextUpcomingSubmission(DateTime nowUtc) {
    CcfddlMilestone? best;
    for (final m in milestones) {
      if (!m.isSubmission) continue;
      final utc = m.utcTime;
      if (utc == null || !utc.isAfter(nowUtc)) continue;
      if (best == null || utc.isBefore(best.utcTime!)) {
        best = m;
      }
    }
    return best;
  }

  /// 已开幕的会议不再等待投稿时间，开幕时间未知时按届次年份兜底。
  bool hasPendingTbd(DateTime nowUtc) {
    final pending = openingUtc?.isAfter(nowUtc) ?? year >= nowUtc.year;
    return pending &&
        milestones.any(
          (m) => m.kind == CcfddlMilestoneKind.submissionDeadline && m.isTbd,
        );
  }
}

/// 历史录用率单条记录。
class CcfddlAcceptanceRecord {
  final int year;
  final int? submitted;
  final int? accepted;
  final double? rate;
  final String? label;
  final String? source;

  const CcfddlAcceptanceRecord({
    required this.year,
    this.submitted,
    this.accepted,
    this.rate,
    this.label,
    this.source,
  });

  double? get ratePercent =>
      rate == null ? null : (rate! * 10000).roundToDouble() / 100.0;

  factory CcfddlAcceptanceRecord.fromJson(Map<String, dynamic> json) {
    int? parseCount(Object? v) {
      if (v == null) return null;
      final n = safeInt(v, fallback: -1);
      return n >= 0 ? n : null;
    }

    final submitted = parseCount(json['submitted']);
    final accepted = parseCount(json['accepted']);
    double? publishedRate;
    if (json['rate'] != null) {
      final r = safeDouble(json['rate'], fallback: -1);
      if (r >= 0 && r <= 1) publishedRate = r;
    }
    final countedRate =
        (submitted != null &&
            submitted > 0 &&
            accepted != null &&
            accepted <= submitted)
        ? accepted / submitted
        : null;
    final rawLabel = safeString(json['str']).trim();
    final legacyLabel = safeString(json['srt']).trim();
    final rawSource = safeString(json['source']).trim();

    return CcfddlAcceptanceRecord(
      year: safeInt(json['year']),
      submitted: submitted,
      accepted: accepted,
      rate: publishedRate ?? countedRate,
      label: rawLabel.isNotEmpty
          ? rawLabel
          : (legacyLabel.isNotEmpty ? legacyLabel : null),
      source: rawSource.isNotEmpty ? rawSource : null,
    );
  }
}

/// 会议系列实体（聚合多届信息与历史录用率）。
///
/// [editions] 与 [acceptanceRates] 均按年份降序排列并封装为不可变列表；
/// [searchIndexText] 预构建小写检索串，避免实时搜索对 391 个会议逐帧拼接字符串。
class CcfddlConference {
  final String conferenceKey;
  final String title;
  final String description;
  final String sub;
  final CcfddlRank rank;
  final String dblp;
  final List<CcfddlEdition> editions;
  final List<CcfddlAcceptanceRecord> acceptanceRates;
  final String searchIndexText;

  CcfddlConference({
    required this.conferenceKey,
    required this.title,
    required this.description,
    required this.sub,
    required this.rank,
    required this.dblp,
    required List<CcfddlEdition> editions,
    List<CcfddlAcceptanceRecord> acceptanceRates = const [],
  }) : editions = List<CcfddlEdition>.unmodifiable(
         [...editions]..sort((a, b) => b.year.compareTo(a.year)),
       ),
       acceptanceRates = List<CcfddlAcceptanceRecord>.unmodifiable(
         [...acceptanceRates]..sort((a, b) => b.year.compareTo(a.year)),
       ),
       searchIndexText = _buildSearchIndexText(
         title: title,
         description: description,
         conferenceKey: conferenceKey,
         sub: sub,
       );

  static String _buildSearchIndexText({
    required String title,
    required String description,
    required String conferenceKey,
    required String sub,
  }) {
    final cat = CcfddlCategory.fromCode(sub);
    return '$title $description $conferenceKey '
            '${cat?.nameZh ?? ""} ${cat?.nameEn ?? ""}'
        .toLowerCase();
  }

  factory CcfddlConference.fromJson(Map<String, dynamic> json) {
    final title = safeString(json['title']).trim();
    final sub = safeString(json['sub']).trim().toUpperCase();
    final rawKey = safeString(json['conference_key']).trim();
    final key = rawKey.isNotEmpty ? rawKey : '$sub/${title.toLowerCase()}';
    final rawRank = json['rank'];
    final rawConfs = json['confs'];
    final editions = rawConfs is List
        ? rawConfs
              .whereType<Map<String, dynamic>>()
              .map(CcfddlEdition.fromJson)
              .toList()
        : <CcfddlEdition>[];

    return CcfddlConference(
      conferenceKey: key,
      title: title,
      description: safeString(json['description']).trim(),
      sub: sub,
      rank: CcfddlRank.fromJson(
        rawRank is Map<String, dynamic> ? rawRank : null,
      ),
      dblp: safeString(json['dblp']).trim(),
      editions: editions,
    );
  }

  CcfddlConference withAcceptanceRates(List<CcfddlAcceptanceRecord> records) {
    if (records.isEmpty && acceptanceRates.isEmpty) return this;
    return CcfddlConference(
      conferenceKey: conferenceKey,
      title: title,
      description: description,
      sub: sub,
      rank: rank,
      dblp: dblp,
      editions: editions,
      acceptanceRates: records,
    );
  }

  CcfddlCategory? get category => CcfddlCategory.fromCode(sub);

  CcfddlEdition? get latestEdition => editions.isEmpty ? null : editions.first;

  CcfddlAcceptanceRecord? get latestAcceptance =>
      acceptanceRates.isEmpty ? null : acceptanceRates.first;

  String? get seriesUrl {
    if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(sub)) return null;
    final slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    if (slug.isEmpty) return null;
    return 'https://ccfddl.com/venues/${sub.toLowerCase()}/$slug/';
  }

  String? venueUrlFor(CcfddlEdition edition) {
    final series = seriesUrl;
    if (series == null || edition.year < 1900 || edition.year > 2200) {
      return null;
    }
    return '${series.substring(0, series.length - 1)}-${edition.year}/';
  }

  String? get dblpUrl =>
      dblp.isEmpty ? null : 'https://dblp.org/db/conf/$dblp/';
}

/// 纯 Dart 时区解析与换算工具（对齐 ccfddl 官方 catalog.js：支持 AoE、UTC/GMT±X、
/// 常见 IANA 固定时区及北美/欧洲/澳新夏令时规则）。
class CcfddlTimezoneParser {
  const CcfddlTimezoneParser._();

  static final RegExp _dateTimeReg = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2}):(\d{2})$',
  );

  static final RegExp _utcOffsetReg = RegExp(
    r'^(?:UTC|GMT)([+-])(\d{1,2})(?::(\d{2}))?$',
    caseSensitive: false,
  );

  static final RegExp _etcGmtReg = RegExp(
    r'^ETC/GMT([+-])(\d{1,2})$',
    caseSensitive: false,
  );

  /// 无夏令时的常见时区（分钟偏移，东为正）。
  static const Map<String, int> _fixedZoneOffsets = <String, int>{
    'UTC': 0,
    'GMT': 0,
    'ETC/UTC': 0,
    'ETC/GMT': 0,
    'Z': 0,
    'CST': 8 * 60,
    'PRC': 8 * 60,
    'HKT': 8 * 60,
    'SGT': 8 * 60,
    'ASIA/SHANGHAI': 8 * 60,
    'ASIA/CHONGQING': 8 * 60,
    'ASIA/HARBIN': 8 * 60,
    'ASIA/TAIPEI': 8 * 60,
    'ASIA/HONG_KONG': 8 * 60,
    'ASIA/SINGAPORE': 8 * 60,
    'ASIA/MACAU': 8 * 60,
    'ASIA/KUALA_LUMPUR': 8 * 60,
    'ASIA/MANILA': 8 * 60,
    'ASIA/TOKYO': 9 * 60,
    'JST': 9 * 60,
    'ASIA/SEOUL': 9 * 60,
    'KST': 9 * 60,
    'ASIA/BANGKOK': 7 * 60,
    'ASIA/HO_CHI_MINH': 7 * 60,
    'ASIA/SAIGON': 7 * 60,
    'ASIA/JAKARTA': 7 * 60,
    'ASIA/PHNOM_PENH': 7 * 60,
    'ASIA/KOLKATA': 5 * 60 + 30,
    'ASIA/CALCUTTA': 5 * 60 + 30,
    'ASIA/KATHMANDU': 5 * 60 + 45,
    'ASIA/DHAKA': 6 * 60,
    'ASIA/DACCA': 6 * 60,
    'ASIA/KARACHI': 5 * 60,
    'ASIA/DUBAI': 4 * 60,
    'ASIA/MUSCAT': 4 * 60,
    'ASIA/TEHRAN': 3 * 60 + 30,
    'EUROPE/MOSCOW': 3 * 60,
    'EUROPE/ISTANBUL': 3 * 60,
    'AFRICA/NAIROBI': 3 * 60,
    'AFRICA/ADDIS_ABABA': 3 * 60,
    'AFRICA/JOHANNESBURG': 2 * 60,
    'AFRICA/HARARE': 2 * 60,
    'AFRICA/LAGOS': 60,
    'AFRICA/ACCRA': 60,
    'AMERICA/SAO_PAULO': -3 * 60,
    'AMERICA/ARGENTINA/BUENOS_AIRES': -3 * 60,
    'AMERICA/MONTEVIDEO': -3 * 60,
    'AMERICA/BOGOTA': -5 * 60,
    'AMERICA/LIMA': -5 * 60,
    'AMERICA/PANAMA': -5 * 60,
    'AMERICA/JAMAICA': -5 * 60,
    'AMERICA/CARACAS': -4 * 60,
    'AMERICA/LA_PAZ': -4 * 60,
    'AMERICA/PHOENIX': -7 * 60,
    'US/ARIZONA': -7 * 60,
    'AMERICA/MEXICO_CITY': -6 * 60,
    'AMERICA/MONTERREY': -6 * 60,
    'PACIFIC/HONOLULU': -10 * 60,
    'US/HAWAII': -10 * 60,
    'AUSTRALIA/PERTH': 8 * 60,
    'AUSTRALIA/BRISBANE': 10 * 60,
    'AUSTRALIA/DARWIN': 9 * 60 + 30,
  };

  /// 含夏令时的常见 IANA 时区及规则。
  static const Map<String, _ZoneRule> _dstZoneRules = <String, _ZoneRule>{
    'PT': _ZoneRule(-8 * 60, _DstRuleKind.us),
    'PST8PDT': _ZoneRule(-8 * 60, _DstRuleKind.us),
    'AMERICA/LOS_ANGELES': _ZoneRule(-8 * 60, _DstRuleKind.us),
    'US/PACIFIC': _ZoneRule(-8 * 60, _DstRuleKind.us),
    'AMERICA/VANCOUVER': _ZoneRule(-8 * 60, _DstRuleKind.us),
    'AMERICA/TIJUANA': _ZoneRule(-8 * 60, _DstRuleKind.us),
    'AMERICA/DENVER': _ZoneRule(-7 * 60, _DstRuleKind.us),
    'US/MOUNTAIN': _ZoneRule(-7 * 60, _DstRuleKind.us),
    'AMERICA/EDMONTON': _ZoneRule(-7 * 60, _DstRuleKind.us),
    'AMERICA/CHICAGO': _ZoneRule(-6 * 60, _DstRuleKind.us),
    'US/CENTRAL': _ZoneRule(-6 * 60, _DstRuleKind.us),
    'AMERICA/WINNIPEG': _ZoneRule(-6 * 60, _DstRuleKind.us),
    'AMERICA/NEW_YORK': _ZoneRule(-5 * 60, _DstRuleKind.us),
    'US/EASTERN': _ZoneRule(-5 * 60, _DstRuleKind.us),
    'AMERICA/TORONTO': _ZoneRule(-5 * 60, _DstRuleKind.us),
    'AMERICA/DETROIT': _ZoneRule(-5 * 60, _DstRuleKind.us),
    'AMERICA/INDIANA/INDIANAPOLIS': _ZoneRule(-5 * 60, _DstRuleKind.us),
    'AMERICA/KENTUCKY/LOUISVILLE': _ZoneRule(-5 * 60, _DstRuleKind.us),
    'AMERICA/ANCHORAGE': _ZoneRule(-9 * 60, _DstRuleKind.us),
    'US/ALASKA': _ZoneRule(-9 * 60, _DstRuleKind.us),
    'AMERICA/HALIFAX': _ZoneRule(-4 * 60, _DstRuleKind.us),
    'CET': _ZoneRule(60, _DstRuleKind.eu),
    'WET': _ZoneRule(0, _DstRuleKind.eu),
    'EET': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/LONDON': _ZoneRule(0, _DstRuleKind.eu),
    'EUROPE/DUBLIN': _ZoneRule(0, _DstRuleKind.eu),
    'EUROPE/LISBON': _ZoneRule(0, _DstRuleKind.eu),
    'EUROPE/BERLIN': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/PARIS': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/MADRID': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/ROME': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/AMSTERDAM': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/BRUSSELS': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/VIENNA': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/ZURICH': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/STOCKHOLM': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/OSLO': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/COPENHAGEN': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/PRAGUE': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/WARSAW': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/BUDAPEST': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/LUXEMBOURG': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/MONACO': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/MALTA': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/BRATISLAVA': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/LJUBLJANA': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/ZAGREB': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/BELGRADE': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/SARAJEVO': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/PODGORICA': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/SKOPJE': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/TIRANA': _ZoneRule(60, _DstRuleKind.eu),
    'EUROPE/ATHENS': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/HELSINKI': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/KYIV': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/KIEV': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/BUCHAREST': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/SOFIA': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/RIGA': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/TALLINN': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/VILNIUS': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'EUROPE/CHISINAU': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'ASIA/NICOSIA': _ZoneRule(2 * 60, _DstRuleKind.eu),
    'AUSTRALIA/SYDNEY': _ZoneRule(10 * 60, _DstRuleKind.au, southern: true),
    'AUSTRALIA/MELBOURNE': _ZoneRule(10 * 60, _DstRuleKind.au, southern: true),
    'AUSTRALIA/CANBERRA': _ZoneRule(10 * 60, _DstRuleKind.au, southern: true),
    'AUSTRALIA/HOBART': _ZoneRule(10 * 60, _DstRuleKind.au, southern: true),
    'AUSTRALIA/ADELAIDE': _ZoneRule(
      9 * 60 + 30,
      _DstRuleKind.au,
      southern: true,
    ),
    'PACIFIC/AUCKLAND': _ZoneRule(12 * 60, _DstRuleKind.nz, southern: true),
  };

  /// 将会议原始截止时间字符串与时区转换为精确 UTC 时间。
  /// 若为 `TBD`、非法日历日期（如 2 月 30 日）或夏令时跳变/重复小时，返回 `null`。
  static DateTime? deadlineToUtc(String? raw, String? timezone) {
    if (raw == null || timezone == null) return null;
    final trimmed = raw.trim();
    final match = _dateTimeReg.firstMatch(trimmed);
    if (match == null) return null;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final hour = int.parse(match.group(4)!);
    final minute = int.parse(match.group(5)!);
    final second = int.parse(match.group(6)!);

    // 校验日历合法性（拒绝 2 月 30 日等会被 DateTime.utc 自动进位的日期）。
    final wallUtc = DateTime.utc(year, month, day, hour, minute, second);
    if (wallUtc.year != year ||
        wallUtc.month != month ||
        wallUtc.day != day ||
        wallUtc.hour != hour ||
        wallUtc.minute != minute ||
        wallUtc.second != second) {
      return null;
    }

    final trimmedTz = timezone.trim();
    final offsetMinutes = _resolveOffsetMinutes(trimmedTz, wallUtc);
    if (offsetMinutes == null ||
        offsetMinutes < -12 * 60 ||
        offsetMinutes > 14 * 60) {
      return null;
    }

    return wallUtc.subtract(Duration(minutes: offsetMinutes));
  }

  static int? _resolveOffsetMinutes(String tz, DateTime wallUtc) {
    final upper = tz.toUpperCase();
    if (upper == 'AOE') return -12 * 60;
    final fixed = _fixedZoneOffsets[upper];
    if (fixed != null) return fixed;
    final rule = _dstZoneRules[upper];
    if (rule != null) return _resolveRuleOffset(rule, wallUtc);
    // IANA Etc/GMT±N 的 N 号与常见直觉相反：Etc/GMT+5 实为 UTC-5。
    final etc = _etcGmtReg.firstMatch(tz);
    if (etc != null) {
      final hours = int.parse(etc.group(2)!);
      if (hours > 14) return null;
      final sign = etc.group(1) == '+' ? -1 : 1;
      return sign * hours * 60;
    }
    final m = _utcOffsetReg.firstMatch(tz);
    if (m != null) {
      final sign = m.group(1) == '-' ? -1 : 1;
      final hours = int.parse(m.group(2)!);
      final mins = m.group(3) != null ? int.parse(m.group(3)!) : 0;
      if (mins >= 60) return null;
      return sign * (hours * 60 + mins);
    }
    return null;
  }

  /// 依据本地区时对应的标准/夏令时 UTC 候选时刻判断实际偏移；
  /// 春季跳变缺口与秋季回拨歧义小时均返回 null。
  static int? _resolveRuleOffset(_ZoneRule rule, DateTime wallUtc) {
    final stdCandidate = wallUtc.subtract(
      Duration(minutes: rule.standardOffsetMinutes),
    );
    final dstCandidate = wallUtc.subtract(
      Duration(minutes: rule.daylightOffsetMinutes),
    );
    final stdValid =
        _offsetAtUtc(rule, stdCandidate) == rule.standardOffsetMinutes;
    final dstValid =
        _offsetAtUtc(rule, dstCandidate) == rule.daylightOffsetMinutes;
    if (stdValid == dstValid) return null;
    return stdValid ? rule.standardOffsetMinutes : rule.daylightOffsetMinutes;
  }

  static int _offsetAtUtc(_ZoneRule rule, DateTime utc) {
    final start = _dstStartUtc(rule, utc.year);
    final end = _dstEndUtc(rule, utc.year);
    final isDst = rule.southernHemisphere
        ? utc.isBefore(end) || !utc.isBefore(start)
        : !utc.isBefore(start) && utc.isBefore(end);
    return isDst ? rule.daylightOffsetMinutes : rule.standardOffsetMinutes;
  }

  static DateTime _dstStartUtc(_ZoneRule rule, int year) {
    switch (rule.dstRule) {
      case _DstRuleKind.us:
        final day = _nthSundayOfMonth(year, 3, 2);
        return DateTime.utc(
          year,
          3,
          day,
          2,
        ).subtract(Duration(minutes: rule.standardOffsetMinutes));
      case _DstRuleKind.eu:
        return DateTime.utc(year, 3, _lastSundayOfMonth(year, 3), 1);
      case _DstRuleKind.au:
        final day = _nthSundayOfMonth(year, 10, 1);
        return DateTime.utc(
          year,
          10,
          day,
          2,
        ).subtract(Duration(minutes: rule.standardOffsetMinutes));
      case _DstRuleKind.nz:
        final day = _lastSundayOfMonth(year, 9);
        return DateTime.utc(
          year,
          9,
          day,
          2,
        ).subtract(Duration(minutes: rule.standardOffsetMinutes));
    }
  }

  static DateTime _dstEndUtc(_ZoneRule rule, int year) {
    switch (rule.dstRule) {
      case _DstRuleKind.us:
        final day = _nthSundayOfMonth(year, 11, 1);
        return DateTime.utc(
          year,
          11,
          day,
          2,
        ).subtract(Duration(minutes: rule.daylightOffsetMinutes));
      case _DstRuleKind.eu:
        return DateTime.utc(year, 10, _lastSundayOfMonth(year, 10), 1);
      case _DstRuleKind.au:
        final day = _nthSundayOfMonth(year, 4, 1);
        return DateTime.utc(
          year,
          4,
          day,
          3,
        ).subtract(Duration(minutes: rule.daylightOffsetMinutes));
      case _DstRuleKind.nz:
        final day = _nthSundayOfMonth(year, 4, 1);
        return DateTime.utc(
          year,
          4,
          day,
          3,
        ).subtract(Duration(minutes: rule.daylightOffsetMinutes));
    }
  }

  static int _nthSundayOfMonth(int year, int month, int nth) {
    final firstDayWeekday = DateTime.utc(
      year,
      month,
      1,
    ).weekday; // Mon=1..Sun=7
    final daysUntilSunday = (DateTime.sunday - firstDayWeekday) % 7;
    final firstSunday = 1 + daysUntilSunday;
    return firstSunday + (nth - 1) * 7;
  }

  static int _lastSundayOfMonth(int year, int month) {
    final daysInMonth = DateTime.utc(year, month + 1, 0).day;
    final lastDayWeekday = DateTime.utc(year, month, daysInMonth).weekday;
    return daysInMonth - (lastDayWeekday % 7);
  }

  /// 将 UTC 时间格式化为北京时间（UTC+8）展示字符串 `yyyy-MM-dd HH:mm:ss`
  /// （偏移量统一复用 [kBeijingUtcOffset]）。
  static String formatUtc8(DateTime utc) {
    final cst = utc.toUtc().add(kBeijingUtcOffset);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${cst.year}-${two(cst.month)}-${two(cst.day)} '
        '${two(cst.hour)}:${two(cst.minute)}:${two(cst.second)}';
  }
}

enum _DstRuleKind { us, eu, au, nz }

class _ZoneRule {
  const _ZoneRule(
    this.standardOffsetMinutes,
    this.dstRule, {
    bool southern = false,
  }) : southernHemisphere = southern;

  final int standardOffsetMinutes;
  final _DstRuleKind dstRule;
  final bool southernHemisphere;

  int get daylightOffsetMinutes => standardOffsetMinutes + 60;
}
