import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/exam_info.dart';
import 'package:bugaoshan/utils/calendar_event_utils.dart';

export 'package:bugaoshan/utils/calendar_event_utils.dart'
    show
        CalendarEventPayload,
        CalendarExportPayload,
        CalendarIcsSerializer,
        CalendarStructuredLocation;

class IcsService {
  const IcsService._();

  static final _examDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final _examDateFormat = DateFormat('yyyy-MM-dd', 'en_US');

  static String genIcs({
    required ScheduleConfig config,
    required List<Course> courses,
    required String teacherLabel,
  }) {
    return CalendarIcsSerializer.serialize(
      productName: 'Course Schedule',
      events: genCourseCalendarEvents(
        config: config,
        courses: courses,
        teacherLabel: teacherLabel,
      ),
    );
  }

  static CalendarExportPayload genCourseExportPayload({
    required ScheduleConfig config,
    required List<Course> courses,
    required String teacherLabel,
  }) {
    final events = genCourseCalendarEvents(
      config: config,
      courses: courses,
      teacherLabel: teacherLabel,
    );
    return CalendarExportPayload.fromEvents(
      fileName: '${safeFileName(config.semesterName)}.ics',
      productName: 'Course Schedule',
      events: events,
    );
  }

  static List<CalendarEventPayload> genCourseCalendarEvents({
    required ScheduleConfig config,
    required List<Course> courses,
    required String teacherLabel,
  }) {
    final events = <CalendarEventPayload>[];

    for (final course in courses) {
      for (int week = course.startWeek; week <= course.endWeek; week++) {
        if (!course.isActiveInWeek(week)) continue;

        final courseDate = config.dateForCourseDay(week, course.dayOfWeek);
        final startTime = config.timeSlots[course.startSection - 1].startTime;
        final endTime = config.timeSlots[course.endSection - 1].endTime;
        final start = _combineDateTime(courseDate, startTime);
        final end = _combineDateTime(courseDate, endTime);
        final location = CalendarLocationMapper.resolve(
          course.location,
          campusName: course.campus,
        );

        events.add(
          CalendarEventPayload(
            start: start,
            end: end,
            title: course.name,
            location: location.title,
            description: '$teacherLabel: ${course.teacher}',
            uid: CalendarEventIdentity.courseUid(
              courseId: course.id,
              week: week,
            ),
            structuredLocation: location.structuredLocation,
          ),
        );
      }
    }

    return events;
  }

  static String genExamIcs({required List<ExamInfo> exams}) {
    return CalendarIcsSerializer.serialize(
      productName: 'Exam Schedule',
      events: genExamCalendarEvents(exams: exams),
    );
  }

  static CalendarExportPayload genExamExportPayload({
    required List<ExamInfo> exams,
    required String fileName,
  }) {
    final events = genExamCalendarEvents(exams: exams);
    return CalendarExportPayload.fromEvents(
      fileName: safeFileName(fileName, allowHyphen: true),
      productName: 'Exam Schedule',
      events: events,
    );
  }

  static String safeFileName(String value, {bool allowHyphen = false}) =>
      CalendarIcsSerializer.safeFileName(value, allowHyphen: allowHyphen);

  static List<CalendarEventPayload> genExamCalendarEvents({
    required List<ExamInfo> exams,
  }) {
    final events = <CalendarEventPayload>[];

    for (final exam in exams) {
      final range = _parseExamDateTimeRange(exam);
      if (range == null) continue;
      final courseName = CalendarEventIdentity.normalizeName(exam.courseName);
      final location = CalendarLocationMapper.resolve(exam.location);

      final description = [
        exam.week,
        '座位号: ${exam.seatNumber}',
        if (exam.ticketNumber.isNotEmpty) '准考证号: ${exam.ticketNumber}',
        if (exam.tip != '无') '提示: ${exam.tip}',
      ].join('\n');

      events.add(
        CalendarEventPayload(
          start: range.start,
          end: range.end,
          title: courseName.endsWith('考试') ? courseName : '$courseName考试',
          location: location.title,
          description: description,
          uid: CalendarEventIdentity.examUid(name: courseName),
          structuredLocation: location.structuredLocation,
        ),
      );
    }

    return events;
  }

  static DateTime _combineDateTime(DateTime date, TimeOfDay time) {
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  static ({DateTime start, DateTime end})? _parseExamDateTimeRange(
    ExamInfo exam,
  ) {
    if (!_examDatePattern.hasMatch(exam.date)) return null;
    // 用 UTC 校验日期，不受设备本地时区的夏令时影响。
    final date = _examDateFormat.tryParseStrict(exam.date, true);
    if (date == null || date.year == 0) return null;

    final timeMatch = RegExp(r'^(\d{2}):(\d{2})-(\d{2}):(\d{2})$')
        .firstMatch(exam.timeRange);
    if (timeMatch == null) return null;

    final startHour = int.parse(timeMatch.group(1)!);
    final startMinute = int.parse(timeMatch.group(2)!);
    final endHour = int.parse(timeMatch.group(3)!);
    final endMinute = int.parse(timeMatch.group(4)!);
    if (startHour > 23 ||
        endHour > 23 ||
        startMinute > 59 ||
        endMinute > 59 ||
        startHour * 60 + startMinute >= endHour * 60 + endMinute) {
      return null;
    }

    return (
      start: DateTime(date.year, date.month, date.day, startHour, startMinute),
      end: DateTime(date.year, date.month, date.day, endHour, endMinute),
    );
  }
}
