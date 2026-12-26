import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_hall_page.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_form_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends ChangeNotifier implements ScuAuthProvider {
  @override
  bool isLoggedIn = true;

  void changeLogin(bool loggedIn) {
    isLoggedIn = loggedIn;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 仅实现表单初始化的四个 GET。记录其余请求，防止只读预览误用写接口。
class _Api implements ServiceApiService {
  Map<String, String> forms = {'447': '学生不在校请假', '444': '其他服务'};
  bool catalogError = false;
  bool disabled = false;
  int catalogCalls = 0;
  final requests = <String>[];
  final unexpected = <Symbol>[];

  @override
  Future<Map<String, String>> fetchAvailableForms() async {
    catalogCalls++;
    if (catalogError) throw const ServiceException('offline');
    return forms;
  }

  @override
  Future<String?> fetchStarterDepartId(String appId) async {
    requests.add('department $appId');
    return '123';
  }

  @override
  Future<Map<String, dynamic>> fetchStartInfo(String appId) async {
    requests.add('info $appId');
    if (disabled) throw const ServiceMatterDisabledException();
    return {'bpmn_id': '77'};
  }

  @override
  Future<ServiceFormDefinition> fetchFormSchema(
    String appId, {
    String starterDepartId = '',
  }) async {
    requests.add('data $appId $starterDepartId');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final preview = appId == '447';
    return ServiceFormDefinition(
      currform: [preview ? 1514 : 1419],
      auth: {
        'User_24': 'require',
        'User_25': 'hidden',
        'Input_1': 'writable',
        if (preview) 'CountryV2_192': 'require',
      },
      data: {'User_24': '预填示例', 'User_25': '隐藏示例'},
    );
  }

  @override
  Future<Map<String, dynamic>> fetchFormPlugins({
    required String bpmnId,
    required String formId,
    String starterDepartId = '',
  }) async {
    requests.add('plugins $formId $bpmnId $starterDepartId');
    return {
      'id': formId,
      'plugins': {
        'User_24': {'description': '姓名'},
        'User_25': {'description': '学号'},
        'Input_1': {'description': '说明'},
        if (formId == '1514') ...{
          'CountryV2_192': {'description': '国家'},
          'Region_105': {'description': '地区'},
          'DataSource_139': {
            'attr': {
              'data': {'sourceid': '8'},
            },
          },
        },
      },
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    unexpected.add(invocation.memberName);
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late _Api api;
  late _Auth auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    api = _Api();
    auth = _Auth();
    getIt.registerSingleton<ServiceApiService>(api);
    getIt.registerSingleton<ScuAuthProvider>(auth);
  });

  tearDown(() async {
    expect(api.unexpected, isEmpty);
    await getIt.reset();
  });

  Future<AppLocalizations> openHall(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ServiceHallPage(),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.of(tester.element(find.byType(ServiceHallPage)))!;
  }

  testWidgets('447 按学校名称展示，只在打开时加载预填，不套用旧表单', (tester) async {
    final l = await openHall(tester);
    expect(find.text('其他服务'), findsNothing);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);
    expect(api.requests, isEmpty);

    await tester.tap(find.text('学生不在校请假'));
    await tester.pumpAndSettle();
    expect(api.requests, [
      'department 447',
      'info 447',
      'data 447 123',
      'plugins 1514 77 123',
    ]);
    expect(find.text('预填示例'), findsOneWidget);
    expect(find.text('隐藏示例'), findsNothing);
    expect(find.text(l.serviceHallOpenOfficial), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(l.leaveSubmit), findsNothing);
    expect(find.text(l.leaveAttachmentAdd), findsNothing);

    auth.changeLogin(false);
    await tester.pumpAndSettle();
    expect(find.text('预填示例'), findsNothing);
    expect(find.text(l.loginRequired), findsOneWidget);
  });

  testWidgets('已知事项暂不可用时在我的申请下方置灰，刷新开放后移回可用区', (tester) async {
    final l = await openHall(tester);
    final heading = find.text(l.serviceHallUnavailable);
    expect(
      tester.getTopLeft(heading).dy,
      greaterThan(tester.getBottomLeft(find.text(l.serviceHallMyAppsTitle)).dy),
    );
    final titles = [
      l.serviceHallLeaveTitle,
      l.serviceHallReturnTitle,
      l.serviceHallSummerLeaveTitle,
      l.serviceHallStayRegisterTitle,
    ];
    for (final title in titles) {
      final tile = find.widgetWithText(ListTile, title);
      expect(tester.widget<ListTile>(tile).enabled, isFalse);
      expect(
        tester.getTopLeft(tile).dy,
        greaterThan(tester.getBottomLeft(heading).dy),
      );
    }
    await tester.tap(find.text(l.serviceHallLeaveTitle));
    await tester.pumpAndSettle();
    expect(api.requests, isEmpty);

    api.forms = {'350': '离校请假', '337': '返校报备', '356': '暑假离校', '357': '留校登记'};
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(api.catalogCalls, 2);
    expect(heading, findsNothing);
    for (final title in titles) {
      expect(find.text(title), findsOneWidget);
    }
    expect(api.requests, isEmpty);
  });

  testWidgets('目录失败可重试，空目录仍有我的申请，重新登录后重新读取目录', (tester) async {
    api.catalogError = true;
    final l = await openHall(tester);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);
    expect(find.text(l.serviceHallNoForms), findsNothing);
    expect(find.text(l.serviceHallUnavailable), findsNothing);
    expect(find.text(l.serviceHallLeaveTitle), findsNothing);
    api.catalogError = false;
    api.forms = {};
    await tester.tap(find.text(l.retry));
    await tester.pumpAndSettle();
    expect(find.text(l.serviceHallNoForms), findsOneWidget);
    expect(find.text(l.serviceHallUnavailable), findsOneWidget);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);

    auth.changeLogin(false);
    await tester.pumpAndSettle();
    api.forms = {'350': '离校请假'};
    auth.changeLogin(true);
    await tester.pumpAndSettle();
    expect(api.catalogCalls, 3);
    expect(find.text(l.serviceHallLeaveTitle), findsOneWidget);
    expect(
      find.widgetWithText(ListTile, l.serviceHallReturnTitle),
      findsOneWidget,
    );
    await tester.tap(find.text(l.serviceHallLeaveTitle));
    await tester.pumpAndSettle();
    expect(find.text(l.leaveSubmit), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(l.serviceHallOpenOfficial), findsNothing);
  });

  testWidgets('350 在目录加载后停用，start-info 先报错也不能回退到可提交表单', (tester) async {
    api.forms = {'350': '离校请假'};
    final l = await openHall(tester);
    api.disabled = true;
    await tester.tap(find.text(l.serviceHallLeaveTitle));
    await tester.pumpAndSettle();
    expect(find.text(l.serviceFormDisabled), findsOneWidget);
    expect(find.text(l.serviceFormSchemaFailed), findsNothing);
    expect(find.text(l.leaveSubmit), findsNothing);
    expect(find.text(l.retry), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
