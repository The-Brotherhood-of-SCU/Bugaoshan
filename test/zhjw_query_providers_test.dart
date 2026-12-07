import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/exam_info.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/class_schedule_inquiry_model.dart';
import 'package:bugaoshan/providers/class_schedule_inquiry_provider.dart';
import 'package:bugaoshan/providers/exam_plan_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/zhjw_api_service.dart';

void main() {
  test('ClassScheduleInquiryProvider ignores stale search result', () async {
    final api = _ControllableClassListApi();
    final provider = ClassScheduleInquiryProvider(api);

    final oldSearch = provider.search();
    await Future<void>.delayed(Duration.zero);
    await provider.setSelectedGrade('2025');
    final latestSearch = provider.search();
    await Future<void>.delayed(Duration.zero);

    api.requests[1].complete((classes: [_classInfo('new')], totalCount: 1));
    await latestSearch;
    api.requests[0].complete((classes: [_classInfo('old')], totalCount: 1));
    await oldSearch;

    expect(provider.classes.single.className, 'new');
    expect(provider.classesState, ClassScheduleInquiryLoadState.loaded);
  });

  test(
    'ExamPlanProvider coalesces load and refresh replaces cached value',
    () async {
      final api = _FakeZhjwApiService();
      final provider = ExamPlanProvider(api);

      await Future.wait([provider.ensureLoaded(), provider.ensureLoaded()]);
      expect(api.examCalls, 1);

      await provider.refresh();
      expect(api.examCalls, 2);
      expect(provider.state, ExamPlanLoadState.loaded);
    },
  );
}

ClassInfo _classInfo(String name) => ClassInfo(
  planCode: 'plan',
  classCode: name,
  planName: '培养方案',
  className: name,
  departmentName: '学院',
  subjectName: '专业',
);

class _FakeZhjwApiService implements ZhjwApiService {
  int examCalls = 0;

  @override
  Future<List<ExamInfo>> fetchExamPlan() async {
    examCalls++;
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ControllableClassListApi implements ZhjwApiService {
  final requests = <Completer<({List<ClassInfo> classes, int totalCount})>>[];

  @override
  Future<({List<ClassInfo> classes, int totalCount})> fetchClassList({
    int pageNum = 1,
    int pageSize = 30,
    String executiveEducationPlanNum = '',
    String yearNum = '',
    String departmentNum = '',
    String subjectNum = '',
    String classNum = '',
  }) {
    final completer = Completer<({List<ClassInfo> classes, int totalCount})>();
    requests.add(completer);
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
