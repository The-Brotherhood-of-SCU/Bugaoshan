import 'package:bugaoshan/utils/app_log.dart';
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

/// 单轮投稿时间线（支持多轮投稿，如 first round / second round）。
class CcfddlTimelineRound {
  final String? abstractDeadline;
  final String deadline;
  final String? rebuttalDeadline;
  final String? decisionDeadline;
  final String? comment;

  const CcfddlTimelineRound({
    this.abstractDeadline,
    required this.deadline,
    this.rebuttalDeadline,
    this.decisionDeadline,
    this.comment,
  });

  factory CcfddlTimelineRound.fromJson(Map<String, dynamic> json) {
    String? optStr(String key) {
      final v = safeString(json[key]).trim();
      return v.isEmpty ? null : v;
    }

    return CcfddlTimelineRound(
      abstractDeadline: optStr('abstract_deadline'),
      deadline: safeString(json['deadline'], fallback: 'TBD').trim(),
      rebuttalDeadline: optStr('rebuttal_deadline'),
      decisionDeadline: optStr('decision_deadline'),
      comment: optStr('comment'),
    );
  }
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

  /// 非 TBD 但因时区未支持或夏令时边界等原因未能解析出精确 UTC 时间。
  bool get isUnresolved => !isTbd && utcTime == null;
}

/// 单届会议信息（如 NeurIPS 2026 / SIGMOD 2027）。
///
/// 构造时一次性解析并冻结 [milestones]，避免列表滚动、搜索和倒计时跳秒时
/// 重复跑正则与时区换算。
class CcfddlEdition {
  final int year;
  final String id;
  final String link;
  final String date;
  final String place;
  final String timezone;
  final String? opening;
  final DateTime? openingUtc;
  final bool? openingIsDerived;
  final List<CcfddlTimelineRound> timeline;
  final List<CcfddlMilestone> milestones;

  CcfddlEdition({
    required this.year,
    required this.id,
    required this.link,
    required this.date,
    required this.place,
    required this.timezone,
    this.opening,
    this.openingIsDerived,
    required List<CcfddlTimelineRound> timeline,
  }) : openingUtc = CcfddlTimezoneParser.deadlineToUtc(opening, timezone),
       timeline = List<CcfddlTimelineRound>.unmodifiable(timeline),
       milestones = List<CcfddlMilestone>.unmodifiable(
         _buildMilestones(timeline, timezone),
       );

  factory CcfddlEdition.fromJson(Map<String, dynamic> json) {
    final rawTimeline = json['timeline'];
    final rounds = <CcfddlTimelineRound>[];
    if (rawTimeline is List) {
      for (final item in rawTimeline) {
        if (item is Map<String, dynamic>) {
          rounds.add(CcfddlTimelineRound.fromJson(item));
        } else if (item is Map) {
          rounds.add(
            CcfddlTimelineRound.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    final rawOpening = safeString(json['opening']).trim();
    final rawDerived = json['opening_is_derived'];
    return CcfddlEdition(
      year: safeInt(json['year']),
      id: safeString(json['id']).trim(),
      link: safeString(json['link']).trim(),
      date: safeString(json['date'], fallback: 'TBD').trim(),
      place: safeString(json['place'], fallback: 'TBD').trim(),
      timezone: safeString(json['timezone'], fallback: 'AoE').trim(),
      opening: rawOpening.isEmpty ? null : rawOpening,
      openingIsDerived: rawDerived is bool ? rawDerived : null,
      timeline: rounds,
    );
  }

  static List<CcfddlMilestone> _buildMilestones(
    List<CcfddlTimelineRound> timeline,
    String timezone,
  ) {
    final list = <CcfddlMilestone>[];
    for (var i = 0; i < timeline.length; i++) {
      final r = timeline[i];
      final roundNum = i + 1;
      void addIfPresent(CcfddlMilestoneKind kind, String? raw) {
        if (raw == null || raw.isEmpty) return;
        list.add(
          CcfddlMilestone(
            kind: kind,
            round: roundNum,
            rawLocalTime: raw,
            timezone: timezone,
            utcTime: CcfddlTimezoneParser.deadlineToUtc(raw, timezone),
            comment: r.comment,
          ),
        );
      }

      addIfPresent(CcfddlMilestoneKind.abstractDeadline, r.abstractDeadline);
      addIfPresent(CcfddlMilestoneKind.submissionDeadline, r.deadline);
      addIfPresent(CcfddlMilestoneKind.rebuttalDeadline, r.rebuttalDeadline);
      addIfPresent(CcfddlMilestoneKind.decisionDeadline, r.decisionDeadline);
    }
    return list;
  }

  /// 获取距离 [nowUtc] 最近的未来投稿/摘要截止节点（优先投稿全文/摘要）。
  CcfddlMilestone? nextUpcomingSubmission(DateTime nowUtc) {
    CcfddlMilestone? best;
    for (final m in milestones) {
      if (m.kind != CcfddlMilestoneKind.abstractDeadline &&
          m.kind != CcfddlMilestoneKind.submissionDeadline) {
        continue;
      }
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
        timeline.any((r) => r.deadline.trim().toUpperCase() == 'TBD');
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
    final rankMap = rawRank is Map<String, dynamic>
        ? rawRank
        : (rawRank is Map ? Map<String, dynamic>.from(rawRank) : null);

    final rawConfs = json['confs'];
    final editions = <CcfddlEdition>[];
    if (rawConfs is List) {
      for (final item in rawConfs) {
        if (item is Map<String, dynamic>) {
          editions.add(CcfddlEdition.fromJson(item));
        } else if (item is Map) {
          editions.add(CcfddlEdition.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return CcfddlConference(
      conferenceKey: key,
      title: title,
      description: safeString(json['description']).trim(),
      sub: sub,
      rank: CcfddlRank.fromJson(rankMap),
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

/// 纯 Dart 时区解析与换算工具（对齐 ccfddl 官方 catalog.js：支持 AoE、UTC±X、PT 北美夏令时）。
class CcfddlTimezoneParser {
  const CcfddlTimezoneParser._();

  static final RegExp _dateTimeReg = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2}):(\d{2})$',
  );

  static final RegExp _utcOffsetReg = RegExp(
    r'^UTC([+-])(\d{1,2})(?::(\d{2}))?$',
    caseSensitive: false,
  );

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
    final offsetMinutes = _resolveOffsetMinutes(
      trimmedTz,
      year: year,
      month: month,
      day: day,
      hour: hour,
    );
    if (offsetMinutes == null ||
        offsetMinutes < -12 * 60 ||
        offsetMinutes > 14 * 60) {
      AppLog.w(
        'CcfddlTimezoneParser',
        '无法解析 CCFDDL 时区 "$trimmedTz" (原始时间: $trimmed)',
      );
      return null;
    }

    return wallUtc.subtract(Duration(minutes: offsetMinutes));
  }

  static int? _resolveOffsetMinutes(
    String tz, {
    required int year,
    required int month,
    required int day,
    required int hour,
  }) {
    final upper = tz.toUpperCase();
    if (upper == 'AOE') return -12 * 60;
    if (upper == 'UTC' ||
        upper == 'GMT' ||
        upper == 'UTC+0' ||
        upper == 'UTC-0') {
      return 0;
    }
    if (upper == 'CST') return 8 * 60;
    if (upper == 'PT') {
      return _pacificOffsetMinutes(year, month, day, hour);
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

  /// 北美太平洋时间（America/Los_Angeles）夏令时计算（2007 年起现行规则）：
  /// - 3 月第 2 个周日 02:00 PST 跳至 03:00 PDT（02:00-02:59 不存在 -> null）
  /// - 11 月第 1 个周日 02:00 PDT 回拨至 01:00 PST（01:00-01:59 重复歧义 -> null，对齐 catalog.js）
  static int? _pacificOffsetMinutes(int year, int month, int day, int hour) {
    if (month < 3 || month > 11) return -8 * 60;
    if (month > 3 && month < 11) return -7 * 60;

    if (month == 3) {
      final secondSunday = _nthSundayOfMonth(year, 3, 2);
      if (day < secondSunday) return -8 * 60;
      if (day > secondSunday) return -7 * 60;
      if (hour < 2) return -8 * 60;
      if (hour == 2) return null; // 春季跳变跳过的小时
      return -7 * 60;
    }

    // month == 11
    final firstSunday = _nthSundayOfMonth(year, 11, 1);
    if (day < firstSunday) return -7 * 60;
    if (day > firstSunday) return -8 * 60;
    if (hour < 1) return -7 * 60;
    if (hour == 1) return null; // 秋季回拨重复的歧义小时
    return -8 * 60;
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

  /// 将 UTC 时间格式化为北京时间（UTC+8）展示字符串 `yyyy-MM-dd HH:mm:ss`
  /// （偏移量统一复用 [kBeijingUtcOffset]）。
  static String formatUtc8(DateTime utc) {
    final cst = utc.toUtc().add(kBeijingUtcOffset);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${cst.year}-${two(cst.month)}-${two(cst.day)} '
        '${two(cst.hour)}:${two(cst.minute)}:${two(cst.second)}';
  }
}
