import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/course_curriculum/course_curriculum_detail_page.dart';
import 'package:bugaoshan/pages/course/widgets/course_grid.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/course_curriculum_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/course_curriculum_model.dart';
import 'package:bugaoshan/scu_backend/zhjw/zhjw_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeZhjwApiService implements ZhjwApiService {
  @override
  Future<List<ClassScheduleInquiryItem>> fetchCourseSchedule({
    required String planCode,
    required String courseCode,
    required String courseSequenceCode,
  }) async {
    return [
      ClassScheduleInquiryItem(
        dayOfWeek: DateTime.monday,
        startPeriod: 1,
        duration: 2,
        courseCode: 'TEST001',
        courseSeq: '01',
        courseName: '测试课程',
        teacherName: '测试教师',
        weeksDescription: '1-16周',
        campus: '江安',
        building: '一教',
        classroom: 'A101',
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues({'showWeekend': false});
    final prefs = await SharedPreferences.getInstance();
    getIt.registerSingleton<AppConfigProvider>(AppConfigProvider(prefs));
    final api = _FakeZhjwApiService();
    getIt.registerSingleton<ZhjwApiService>(api);
    getIt.registerSingleton<CourseCurriculumProvider>(
      CourseCurriculumProvider(api),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('大字号下课程课表网格只保留一个纵向滚动容器且可滚到底', (tester) async {
    // #453：外层 SingleChildScrollView + 写死高度 SizedBox 会让内层滚动视口
    // 恰好等于内容高度，纵向手势被内层吞掉，看不到晚间节次。
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CourseCurriculumDetailPage(
          courseInfo: CourseSectionInfo(
            planCode: 'PLAN',
            planName: '测试培养方案',
            courseCode: 'TEST001',
            courseName: '测试课程',
            courseSeq: '01',
            credits: '3',
            category: '必修',
            examType: '考试',
            department: '测试学院',
            teachers: '测试教师',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.ancestor(
        of: find.byType(CourseGrid).first,
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );

    // 排除课程卡片内部用于裁字的 NeverScrollableScrollPhysics 滚动器。
    final gridScrollable = find.descendant(
      of: find.byType(CourseGrid).first,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable &&
            widget.physics is! NeverScrollableScrollPhysics,
      ),
    );
    expect(gridScrollable, findsOneWidget);

    final position = tester.state<ScrollableState>(gridScrollable).position;
    expect(position.maxScrollExtent, greaterThan(100));
  });
}
