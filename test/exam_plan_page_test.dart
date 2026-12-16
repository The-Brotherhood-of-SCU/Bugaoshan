import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/pages/campus/exam_plan/exam_plan_page.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/exam_info.dart';
import 'package:bugaoshan/providers/exam_plan_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/zhjw_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');

void main() {
  late AppConfigProvider config;
  late _ControllableExamApi api;

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues({});
    config = AppConfigProvider(await SharedPreferences.getInstance());
    api = _ControllableExamApi();
    getIt.registerSingleton<AppConfigProvider>(config);
    getIt.registerSingleton<ExamPlanProvider>(ExamPlanProvider(api));
    getIt.registerSingleton<ScuAuthProvider>(_FakeScuAuthProvider());
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_launcherChannel, null);
    await getIt.reset();
  });

  Future<AppLocalizations> showPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ExamPlanPage(),
      ),
    );
    await tester.pump();
    return AppLocalizations.of(tester.element(find.byType(ExamPlanPage)))!;
  }

  testWidgets('shows export action after exams finish loading', (tester) async {
    final l10n = await showPage(tester);
    expect(api.requests, hasLength(1));
    expect(find.byTooltip(l10n.exportExamPlan), findsNothing);

    api.requests.single.complete([_exam]);
    await tester.pump();

    expect(find.byTooltip(l10n.exportExamPlan), findsOneWidget);
    expect(find.text(l10n.examPlanEmptyHint), findsNothing);
  });

  testWidgets('guides undergraduates when a query returns no exams', (
    tester,
  ) async {
    final l10n = await showPage(tester);
    expect(find.text(l10n.examPlanEmptyHint), findsNothing);

    api.requests.single.complete([]);
    await tester.pump();

    expect(find.text(l10n.examPlanNoData), findsOneWidget);
    expect(find.text(l10n.examPlanEmptyHint), findsOneWidget);
    expect(find.text(l10n.examPlanPrerequisiteRequired), findsNothing);
  });

  testWidgets('opens the official portal and lets the student retry', (
    tester,
  ) async {
    final launches = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_launcherChannel, (call) async {
          launches.add(call);
          return true;
        });

    final l10n = await showPage(tester);
    api.requests.single.completeError(const ExamPlanPrerequisiteException());
    await tester.pump();

    expect(find.text(l10n.examPlanPrerequisiteRequired), findsOneWidget);
    expect(find.text(l10n.examPlanPrerequisiteSteps), findsOneWidget);
    expect(launches, isEmpty);

    await tester.tap(find.text(l10n.examPlanOpenPortal));
    await tester.pump();
    expect(launches.single.method, 'launch');
    expect(launches.single.arguments['url'], 'https://my.scu.edu.cn');
    expect(launches.single.arguments['useWebView'], isFalse);

    await tester.tap(find.text(l10n.retry));
    expect(api.requests, hasLength(2));
    api.requests.last.complete([_exam]);
    await tester.pump();

    expect(find.text(l10n.examPlanPrerequisiteRequired), findsNothing);
    expect(find.text(_exam.courseName), findsOneWidget);
  });

  testWidgets('graduate mode does not show the undergraduate hint', (
    tester,
  ) async {
    config.studentType.value = StudentType.graduate;
    final l10n = await showPage(tester);
    api.requests.single.complete([]);
    await tester.pump();

    expect(find.text(l10n.examPlanNoData), findsOneWidget);
    expect(find.text(l10n.examPlanEmptyHint), findsNothing);
    expect(find.text(l10n.examPlanOpenPortal), findsNothing);
  });

  testWidgets('unrelated service failures show the regular retry state', (
    tester,
  ) async {
    final l10n = await showPage(tester);
    api.requests.single.completeError(const ServiceException('server error'));
    await tester.pump();

    expect(find.text(l10n.retry), findsOneWidget);
    expect(find.text(l10n.examPlanEmptyHint), findsNothing);
    expect(find.text(l10n.examPlanOpenPortal), findsNothing);
  });
}

const _exam = ExamInfo(
  courseName: '测试课程',
  week: '第 1 周',
  date: '2030-01-01',
  weekday: '星期二',
  timeRange: '09:00-11:00',
  location: '一教 A101',
  seatNumber: '1',
  ticketNumber: '',
  tip: '无',
);

class _ControllableExamApi implements ZhjwApiService {
  final requests = <Completer<List<ExamInfo>>>[];

  @override
  Future<List<ExamInfo>> fetchExamPlan() {
    final request = Completer<List<ExamInfo>>();
    requests.add(request);
    return request.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScuAuthProvider extends ChangeNotifier implements ScuAuthProvider {
  @override
  bool get isLoggedIn => true;

  @override
  bool get isAutoLoggingIn => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
