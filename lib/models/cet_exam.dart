/// 仅提供笔试参考时段。考试日期由考生根据当次公告或准考证确认。
/// https://cet.neea.edu.cn/xhtml1/report/2609/1-1.htm
enum CetLevel {
  four('CET-4', 9, '11:20'),
  six('CET-6', 15, '17:25');

  const CetLevel(this.label, this.startHour, this.endTime);
  final String label;
  final int startHour;
  final String endTime;

  String get timeRange => '${startHour.toString().padLeft(2, '0')}:00–$endTime';
}

/// 只保存笔试级别、北京时间的日历日期和提醒开关，无需考生个人信息。
class CetExam {
  const CetExam({required this.level, required this.date, this.notify = false});

  final CetLevel level;
  final DateTime date;
  final bool notify;

  static const beijingOffset = Duration(hours: 8);
  static const reminderHours = [24, 1];

  bool canRemindAt(DateTime now) =>
      startUtc.subtract(Duration(hours: reminderHours.last)).isAfter(now);

  // 日期选择器仅提供年月日，不能直接把设备本地时间当作北京时间。
  DateTime get startUtc => DateTime.utc(
    date.year,
    date.month,
    date.day,
    level.startHour,
  ).subtract(beijingOffset);

  String get dateLabel => date.toIso8601String().split('T').first;

  CetExam copyWith({CetLevel? level, DateTime? date, bool? notify}) => CetExam(
    level: level ?? this.level,
    date: date ?? this.date,
    notify: notify ?? this.notify,
  );

  List<String> toPrefs() => [level.label, dateLabel, notify.toString()];

  static CetExam? fromPrefs(Object? data) {
    if (data case [String label, String day, String flag]) {
      final level = CetLevel.values.where((e) => e.label == label).firstOrNull;
      if (level == null || day.length != 10) return null;
      final date = DateTime.tryParse(day);
      if (date == null) return null;
      final exam = CetExam(level: level, date: date, notify: flag == 'true');
      // 拒绝 DateTime.parse 自动进位的无效日期。
      if (exam.dateLabel == day) return exam;
    }
    return null;
  }
}
