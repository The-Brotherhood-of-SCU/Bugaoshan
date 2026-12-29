/// 日历导出相关的数据模型与 RFC 5545 iCalendar 序列化工具。
///
/// 从 `calendar_event_utils.dart` 拆分而来，纯 Dart 无 Flutter UI 依赖，
/// 供课表、考试、官方校历与 CCFDDL 学术会议日历导出共用。
library;

/// 结构化地理位置（写入 iCalendar GEO / X-APPLE-STRUCTURED-LOCATION）。
class CalendarStructuredLocation {
  final String title;
  final double? latitude;
  final double? longitude;
  final double? radius;

  const CalendarStructuredLocation({
    required this.title,
    this.latitude,
    this.longitude,
    this.radius,
  });

  Map<String, Object> toPlatformJson() {
    return {
      'title': title,
      'latitude': ?latitude,
      'longitude': ?longitude,
      'radius': ?radius,
    };
  }
}

/// 位置解析结果：展示标题 + 可选的结构化坐标。
class CalendarResolvedLocation {
  final String title;
  final CalendarStructuredLocation? structuredLocation;

  const CalendarResolvedLocation({
    required this.title,
    this.structuredLocation,
  });
}

/// 导出动作的通用载荷：文件名 + .ics 内容 + 平台事件列表。
class CalendarExportPayload {
  final String fileName;
  final String icsContent;
  final List<Map<String, Object>> events;

  const CalendarExportPayload({
    required this.fileName,
    required this.icsContent,
    required this.events,
  });

  /// 从统一事件列表一次构建 `.ics` 文本与原生平台日历载荷。
  factory CalendarExportPayload.fromEvents({
    required String fileName,
    required String productName,
    required List<CalendarEventPayload> events,
  }) {
    return CalendarExportPayload(
      fileName: fileName,
      icsContent: CalendarIcsSerializer.serialize(
        productName: productName,
        events: events,
      ),
      events: events.map((event) => event.toPlatformJson()).toList(),
    );
  }
}

/// 单条日历事件载荷（供 .ics 生成与系统日历导入共用）。
class CalendarEventPayload {
  final DateTime start;
  final DateTime end;
  final String title;
  final String location;
  final String description;
  final String uid;
  final String timeZone;
  final CalendarStructuredLocation? structuredLocation;

  /// 系统日历提醒提前量（分钟，从事件开始时间起算）；为 null 时不生成提醒。
  /// `0` 表示事件开始时提醒。
  final int? alarmMinutesBefore;

  const CalendarEventPayload({
    required this.start,
    required this.end,
    required this.title,
    required this.location,
    required this.description,
    required this.uid,
    this.timeZone = 'Asia/Shanghai',
    this.structuredLocation,
    this.alarmMinutesBefore,
  });

  Map<String, Object> toPlatformJson() {
    final payload = <String, Object>{
      'title': title,
      'location': location,
      'notes': description,
      'uid': uid,
      'timeZone': timeZone,
      'start': _dateComponents(start),
      'end': _dateComponents(end),
    };
    if (alarmMinutesBefore != null) {
      payload['alarmMinutesBefore'] = alarmMinutesBefore!;
    }
    final structuredLocation = this.structuredLocation;
    if (structuredLocation != null) {
      payload['structuredLocation'] = structuredLocation.toPlatformJson();
    }
    return payload;
  }

  static Map<String, int> _dateComponents(DateTime dateTime) {
    return {
      'year': dateTime.year,
      'month': dateTime.month,
      'day': dateTime.day,
      'hour': dateTime.hour,
      'minute': dateTime.minute,
      if (dateTime.second != 0) 'second': dateTime.second,
    };
  }
}

/// RFC 5545 iCalendar (`.ics`) 统一序列化器。
class CalendarIcsSerializer {
  const CalendarIcsSerializer._();

  static String safeFileName(String value, {bool allowHyphen = false}) {
    final sanitized = value.replaceAll(
      RegExp(allowHyphen ? r'[^\w\u4e00-\u9fff.-]' : r'[^\w\u4e00-\u9fff.]'),
      '_',
    );
    return sanitized.isEmpty ? 'calendar' : sanitized;
  }

  static const int _maxLineOctets = 75;

  static String serialize({
    required String productName,
    required Iterable<CalendarEventPayload> events,
  }) {
    final buffer = StringBuffer();
    _writeCalendarHeader(buffer, productName);
    for (final event in events) {
      _writeCalendarEvent(buffer, event);
    }
    _writeLine(buffer, 'END:VCALENDAR');
    return buffer.toString();
  }

  static void _writeCalendarHeader(StringBuffer buffer, String productName) {
    _writeLine(buffer, 'BEGIN:VCALENDAR');
    _writeLine(buffer, 'VERSION:2.0');
    _writeLine(buffer, 'PRODID:-//Bugaoshan//$productName//EN');
    _writeLine(buffer, 'CALSCALE:GREGORIAN');
    _writeLine(buffer, 'METHOD:PUBLISH');
    _writeLine(buffer, 'X-WR-TIMEZONE:Asia/Shanghai');
    _writeLine(buffer, 'BEGIN:VTIMEZONE');
    _writeLine(buffer, 'TZID:Asia/Shanghai');
    _writeLine(buffer, 'BEGIN:STANDARD');
    _writeLine(buffer, 'TZOFFSETFROM:+0800');
    _writeLine(buffer, 'TZOFFSETTO:+0800');
    _writeLine(buffer, 'TZNAME:CST');
    _writeLine(buffer, 'DTSTART:19700101T000000');
    _writeLine(buffer, 'RRULE:FREQ=YEARLY;BYDAY=1SU;BYMONTH=3');
    _writeLine(buffer, 'END:STANDARD');
    _writeLine(buffer, 'BEGIN:DAYLIGHT');
    _writeLine(buffer, 'TZOFFSETFROM:+0800');
    _writeLine(buffer, 'TZOFFSETTO:+0800');
    _writeLine(buffer, 'TZNAME:CST');
    _writeLine(buffer, 'DTSTART:19700101T000000');
    _writeLine(buffer, 'RRULE:FREQ=YEARLY;BYDAY=1SU;BYMONTH=11');
    _writeLine(buffer, 'END:DAYLIGHT');
    _writeLine(buffer, 'END:VTIMEZONE');
  }

  static void _writeCalendarEvent(
    StringBuffer buffer,
    CalendarEventPayload event,
  ) {
    _writeLine(buffer, 'BEGIN:VEVENT');
    _writeLine(
      buffer,
      'DTSTART;TZID=${event.timeZone}:${formatIcsDate(event.start)}',
    );
    _writeLine(
      buffer,
      'DTEND;TZID=${event.timeZone}:${formatIcsDate(event.end)}',
    );
    _writeLine(buffer, 'SUMMARY:${escapeIcsText(event.title)}');
    _writeLine(buffer, 'LOCATION:${escapeIcsText(event.location)}');

    final structuredLocation = event.structuredLocation;
    if (structuredLocation != null &&
        structuredLocation.latitude != null &&
        structuredLocation.longitude != null) {
      _writeLine(
        buffer,
        'GEO:${structuredLocation.latitude};${structuredLocation.longitude}',
      );
      final radius = structuredLocation.radius?.toInt() ?? 100;
      final escapedLoc = escapeIcsText(event.location);
      _writeLine(
        buffer,
        'X-APPLE-STRUCTURED-LOCATION;VALUE=URI;X-ADDRESS="$escapedLoc";'
        'X-APPLE-RADIUS=$radius;X-TITLE="$escapedLoc":'
        'geo:${structuredLocation.latitude},${structuredLocation.longitude}',
      );
    }

    _writeLine(buffer, 'DESCRIPTION:${escapeIcsText(event.description)}');
    final alarmMinutesBefore = event.alarmMinutesBefore;
    if (alarmMinutesBefore != null) {
      _writeLine(buffer, 'BEGIN:VALARM');
      _writeLine(buffer, 'ACTION:DISPLAY');
      _writeLine(buffer, 'DESCRIPTION:${escapeIcsText(event.title)}');
      _writeLine(
        buffer,
        alarmMinutesBefore <= 0
            ? 'TRIGGER:PT0S'
            : 'TRIGGER:-PT${alarmMinutesBefore}M',
      );
      _writeLine(buffer, 'END:VALARM');
    }
    _writeLine(buffer, 'UID:${event.uid}');
    _writeLine(buffer, 'END:VEVENT');
  }

  /// 按 RFC 5545 §3.1 输出内容行：CRLF 换行，超 75 字节按 UTF-8 字符边界折行，
  /// 续行以单个空格开头（计入 75 字节上限）。
  static void _writeLine(StringBuffer buffer, String line) {
    var usedOctets = 0;
    for (final rune in line.runes) {
      final runeOctets = _utf8RuneOctets(rune);
      if (usedOctets > 0 && usedOctets + runeOctets > _maxLineOctets) {
        buffer.write('\r\n ');
        usedOctets = 1;
      }
      buffer.writeCharCode(rune);
      usedOctets += runeOctets;
    }
    buffer.write('\r\n');
  }

  static int _utf8RuneOctets(int rune) {
    if (rune <= 0x7F) return 1;
    if (rune <= 0x7FF) return 2;
    if (rune <= 0xFFFF) return 3;
    return 4;
  }

  static String formatIcsDate(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}${two(dt.month)}${two(dt.day)}'
        'T${two(dt.hour)}${two(dt.minute)}${two(dt.second)}';
  }

  static String escapeIcsText(String text) {
    return text
        .replaceAll('\\', '\\\\')
        .replaceAll('\n', '\\n')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;');
  }
}
