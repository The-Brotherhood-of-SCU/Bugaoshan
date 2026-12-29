import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_hall_page.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_form_models.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/service_quickjs.dart';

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

/// 所有请求使用本地假数据，模拟提交仅保存到内存。
class _Api implements ServiceApiService {
  Map<String, String> forms = {'447': '学生不在校请假', '999': '证明申请'};
  Map<String, String> unavailable = {};
  bool catalogError = false;
  bool disabled = false;
  String? validation;
  final catalogTypes = <StudentType>[];
  int get catalogCalls => catalogTypes.length;
  Map<String, dynamic>? submitted;
  @override
  Future<void> submitMatter(
    String appId,
    Map<String, dynamic> formData, {
    String starterDepartId = '',
    List<ServiceApproverSelection>? specialApprovers,
  }) async {
    requests.add('mock submit $appId $starterDepartId');
    submitted = formData;
  }

  @override
  Future<List<ServiceCountry>> fetchCountries() async => [
    ServiceCountry.tryParse({'id': 156, 'name': '中国'})!,
    ServiceCountry.tryParse({'id': 344, 'name': '隐藏地区'})!,
    ServiceCountry.tryParse({'id': '036', 'name': '澳大利亚'})!,
  ];

  @override
  Future<List<dynamic>> fetchProvinces() async => [
    {
      'label': '四川省',
      'value': '510000',
      'children': {
        '1': {
          'label': '成都市',
          'value': '510100',
          'children': [
            {'label': '武侯区', 'value': '510107'},
          ],
        },
      },
    },
  ];

  final requests = <String>[];
  final unexpected = <Symbol>[];

  @override
  Future<List<ServiceAppInfo>> fetchFormCatalog({
    StudentType studentType = StudentType.undergraduate,
  }) async {
    catalogTypes.add(studentType);
    if (catalogError) throw const ServiceException('offline');
    return [
      for (final entry in forms.entries)
        (appId: entry.key, title: entry.value, available: true),
      for (final entry in unavailable.entries)
        (appId: entry.key, title: entry.value, available: false),
    ];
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
    if (appId == '502') {
      return ServiceFormDefinition.fromJson({
        'currform': [71, 72],
        'auth': {
          for (final id in ['71', '72']) id: {'Input_1': 'require'},
        },
        'data': {
          '71': {'Input_1': '甲'},
          '72': {'Input_1': '乙'},
        },
      });
    }
    if (appId == '503') {
      return ServiceFormDefinition(
        currform: [81],
        auth: {
          'Radio_1': 'writable',
          'Input_2': 'require',
          'Input_3': 'writable',
          'Calendar_4': 'writable',
          'Input_5': 'writable',
          'ShowHide_6': 'writable',
        },
        data: {},
      );
    }
    if (appId == '447') {
      return ServiceFormDefinition(
        currform: [1514],
        auth: {
          'Input_157': 'front_readonly',
          'CountryV2_192': 'require',
          'Region_105': 'writable',
          'ShowHide_197': 'writable',
        },
        data: {'Input_157': '示例老师'},
      );
    }
    final preview = appId == '999';
    return ServiceFormDefinition(
      currform: [preview ? 9999 : 1419],
      auth: {
        'User_24': 'require',
        'User_25': 'hidden',
        'Input_1': 'writable',
        if (preview) 'Unknown_192': 'require',
        if (validation != null) 'Validate_3': 'writable',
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
    if (formId == '81') {
      return {
        'id': formId,
        'plugins': {
          'Radio_1': {
            'description': '填写日期',
            'sort': 1,
            'attr': {
              'data': {
                'options': [
                  {'value': '1', 'name': '显示日期'},
                  {'value': '2', 'name': '隐藏日期'},
                ],
              },
            },
          },
          'Input_2': {'description': '甲项', 'sort': 2},
          'Input_3': {'description': '乙项', 'sort': 3},
          'Calendar_4': {'description': '日期', 'sort': 4},
          'Input_5': {'description': '丙项', 'sort': 5},
          'ShowHide_6': {
            'attr': {
              'data': {
                'conditions': [
                  {'expression': 'true'},
                  {'expression': '{p_Radio_1}==1'},
                ],
                'controls': [
                  for (var i = 0; i < 2; i++)
                    {
                      'conkey': i,
                      'setInfo': {
                        'isShow': i,
                        'plugins': ['Calendar_4'],
                      },
                    },
                ],
              },
            },
          },
        },
      };
    }
    if (formId == '1514') {
      return {
        'id': formId,
        'plugins': {
          'Input_157': {'description': '辅导员姓名'},
          'CountryV2_192': {
            'description': '国家',
            'attr': {
              'data': {
                'hideCountry': [344],
              },
            },
          },
          'Region_105': {
            'description': '所在地',
            'attr': {
              'data': {'limitval': '2', 'verifyFull': true},
            },
          },
          'ShowHide_197': {
            'attr': {
              'data': {
                'conditions': [
                  {'expression': 'true'},
                  {'expression': "{p_CountryV2_192}=='中国'"},
                ],
                'controls': [
                  for (var i = 0; i < 2; i++)
                    {
                      'conkey': i,
                      'setInfo': {
                        'isShow': i,
                        'isRequired': i,
                        'plugins': ['Region_105'],
                      },
                    },
                ],
              },
            },
          },
        },
      };
    }
    return {
      'id': formId,
      'plugins': {
        'User_24': {'description': '姓名'},
        'User_25': {'description': '学号'},
        'Input_1': {'description': '说明'},
        if (validation != null)
          'Validate_3': {
            'description': '规则检查',
            'attr': {
              'data': {'type': 2, 'rule': validation},
            },
          },
        if (formId == '9999') ...{
          'Unknown_192': {'description': '不支持的必填组件'},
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
    getIt.registerSingleton<AppConfigProvider>(
      AppConfigProvider(await SharedPreferences.getInstance()),
    );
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

  testWidgetsWithQuickJs('447 在应用内选择国家，国内地址只选到市，模拟请求包含学校字段', (tester) async {
    final l = await openHall(tester);
    Future<void> tap(String value) async {
      final target = find.text(value).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('学生不在校请假');
    expect(find.text('辅导员'), findsOneWidget);
    expect(find.text('辅导员姓名'), findsNothing);
    expect(find.text('示例老师'), findsOneWidget);
    expect(find.text(l.serviceHallOpenOfficial), findsNothing);
    expect(find.text(l.regionProvince), findsNothing);
    await tap(l.serviceFormSelectHint);
    expect(find.text('隐藏地区'), findsNothing);
    await tap('中国');
    expect(find.text(l.regionProvince), findsOneWidget);
    await tap(l.serviceFormSelectHint);
    await tap('四川省');
    await tap(l.serviceFormSelectHint);
    await tap('成都市');
    expect(find.text(l.regionArea), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tap(l.leaveSubmit);
    expect(api.requests.last, 'mock submit 447 123');
    expect(api.submitted!['1514']['Input_157'], '示例老师');
    expect(api.submitted!['1514']['CountryV2_192'], [
      {'id': 156, 'name': '中国'},
    ]);
    expect(api.submitted!['1514']['Region_105']['address'], '四川省/成都市');
  });

  testWidgetsWithQuickJs('相邻同类字段共享面板，日期联动拆分与合并保留独立值和必填标记', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1100);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    api.forms = {'503': '信息登记'};
    final l = await openHall(tester);
    await tester.tap(find.text('信息登记'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    Element paneOf(int index) => tester.element(
      find.ancestor(of: fields.at(index), matching: find.byType(StyledCard)),
    );
    expect(fields, findsNWidgets(3));
    expect(paneOf(0), same(paneOf(1)));
    expect(paneOf(0), same(paneOf(2)));
    expect(find.byType(StyledCard), findsNWidgets(2));
    expect(
      tester
          .widgetList<CardSection>(find.byType(CardSection))
          .map((s) => (s.title, s.requiredMark)),
      [('填写日期', false), ('甲项', true), ('乙项', false), ('丙项', false)],
    );
    for (var i = 0; i < 3; i++) {
      await tester.enterText(fields.at(i), '值$i');
    }
    await tester.tap(find.text('显示日期'));
    await tester.pumpAndSettle();
    expect(find.byType(StyledCard), findsNWidgets(4));
    expect(paneOf(0), same(paneOf(1)));
    expect(paneOf(0), isNot(same(paneOf(2))));
    expect(find.text('值2'), findsOneWidget);
    await tester.tap(find.text('隐藏日期'));
    await tester.pumpAndSettle();
    expect(paneOf(0), same(paneOf(2)));
    expect(find.text('值2'), findsOneWidget);
    await tester.tap(find.text(l.leaveSubmit));
    await tester.pumpAndSettle();
    expect(api.submitted!['81'], containsPair('Input_2', '值0'));
    expect(api.submitted!['81'], containsPair('Input_3', '值1'));
    expect(api.submitted!['81'], containsPair('Input_5', '值2'));
  });

  testWidgets('多张活动表共享字段键时预填与模拟提交按表单编号隔离', (tester) async {
    api.forms = {'502': '多表事项'};
    final l = await openHall(tester);
    await tester.tap(find.text('多表事项'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.byType(StyledCard), findsNWidgets(2));
    expect(find.text('甲'), findsOneWidget);
    expect(find.text('乙'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '新值');
    await tester.tap(find.text(l.leaveSubmit));
    await tester.pumpAndSettle();
    expect(api.submitted, {
      '71': {'Input_1': '甲'},
      '72': {'Input_1': '新值'},
    });
  });

  testWidgets('出现未知必填组件时继续解析其余字段，仅预览且不发起提交', (tester) async {
    final l = await openHall(tester);
    expect(find.text('学生不在校请假'), findsOneWidget);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);
    expect(api.requests, isEmpty);

    await tester.tap(find.text('证明申请'));
    await tester.pumpAndSettle();
    expect(api.requests, [
      'department 999',
      'info 999',
      'data 999 123',
      'plugins 9999 77 123',
    ]);
    expect(find.text('预填示例'), findsOneWidget);
    expect(find.text('隐藏示例'), findsNothing);
    expect(find.text('说明'), findsOneWidget);
    expect(find.text('不支持的必填组件'), findsOneWidget);
    expect(find.text(l.serviceFormUnsupportedField), findsOneWidget);
    expect(find.text('地区'), findsNothing);
    expect(api.submitted, isNull);
    expect(find.text(l.serviceHallOpenOfficial), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(l.leaveSubmit), findsNothing);
    expect(find.text(l.leaveAttachmentAdd), findsNothing);

    auth.changeLogin(false);
    await tester.pumpAndSettle();
    expect(find.text('预填示例'), findsNothing);
    expect(find.text(l.loginRequired), findsOneWidget);
  });

  testWidgetsWithQuickJs('校验表达式执行出错时立即转到只读预览，不发起申请', (tester) async {
    api.forms = {'501': '模拟规则异常'};
    // 合法的词元组合，但第一次 length 的结果是数字，不能再连续取长度。
    api.validation = '{p_Input_1}.length.length.length > 0';
    final l = await openHall(tester);
    await tester.tap(find.text('模拟规则异常'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.leaveSubmit));
    await tester.pumpAndSettle();
    expect(api.submitted, isNull);
    expect(find.text(l.serviceHallPreviewHint), findsOneWidget);
    expect(find.text(l.serviceHallOpenOfficial), findsOneWidget);
    expect(find.text('规则检查'), findsOneWidget);
    expect(find.text(l.leaveSubmit), findsNothing);
  });

  testWidgets('未注册的新事项同样使用原生编辑器，按服务端标题和字段显示', (tester) async {
    api.forms = {'501': '学生证明', '447': '学生不在校请假'};
    final l = await openHall(tester);
    await tester.tap(find.text('学生证明'));
    await tester.pumpAndSettle();
    expect(find.text('说明'), findsOneWidget);
    expect(find.text(l.leaveSubmit), findsOneWidget);
    expect(find.text(l.serviceHallOpenOfficial), findsNothing);
    expect(api.requests, contains('data 501 123'));
  });

  testWidgets('只有学校明确标记未开放的表单才置灰，刷新后以新目录为准', (tester) async {
    api.unavailable = {'701': '新生材料登记', '702': '证明补办'};
    final l = await openHall(tester);
    final heading = find.text(l.serviceHallUnavailable);
    expect(
      tester.getTopLeft(heading).dy,
      greaterThan(tester.getBottomLeft(find.text(l.serviceHallMyAppsTitle)).dy),
    );
    expect(find.text('离校请假'), findsNothing);
    for (final title in api.unavailable.values) {
      final tile = find.widgetWithText(ListTile, title);
      expect(tester.widget<ListTile>(tile).enabled, isFalse);
      expect(
        tester.getTopLeft(tile).dy,
        greaterThan(tester.getBottomLeft(heading).dy),
      );
    }
    await tester.tap(find.text('新生材料登记'));
    await tester.pumpAndSettle();
    expect(api.requests, isEmpty);
    api.forms = {'701': '新生材料登记'};
    api.unavailable = {};
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(api.catalogCalls, 2);
    expect(heading, findsNothing);
    expect(find.text('证明补办'), findsNothing);
    expect(find.text('学生不在校请假'), findsNothing);
    await tester.tap(find.text('新生材料登记'));
    await tester.pumpAndSettle();
    expect(api.requests, contains('data 701 123'));
    expect(find.text(l.leaveSubmit), findsOneWidget);
  });

  testWidgets('只有未开放表单时显示接口名称，切换账号后不保留', (tester) async {
    api.forms = {};
    api.unavailable = {'658': '暑期项目报名'};
    final l = await openHall(tester);
    expect(find.text(l.serviceHallUnavailable), findsOneWidget);
    expect(find.text('暑期项目报名'), findsOneWidget);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);
    auth.changeLogin(false);
    await tester.pumpAndSettle();
    api.unavailable = {};
    auth.changeLogin(true);
    await tester.pumpAndSettle();
    expect(find.text(l.serviceHallUnavailable), findsNothing);
    expect(find.text('暑期项目报名'), findsNothing);
  });

  testWidgets('切换学生类型立即更新目录，下拉刷新继续使用当前类型', (tester) async {
    await openHall(tester);
    expect(api.catalogTypes, [StudentType.undergraduate]);
    api.forms = {'711': '研究生事项'};
    getIt<AppConfigProvider>().studentType.value = StudentType.graduate;
    await tester.pumpAndSettle();
    expect(find.text('学生不在校请假'), findsNothing);
    expect(find.text('研究生事项'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(api.catalogTypes, [
      StudentType.undergraduate,
      StudentType.graduate,
      StudentType.graduate,
    ]);
  });

  testWidgets('目录失败可重试，空目录仍有我的申请，重新登录后重新读取目录', (tester) async {
    api.catalogError = true;
    final l = await openHall(tester);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);
    expect(find.text(l.serviceHallNoForms), findsNothing);
    expect(find.text(l.serviceHallUnavailable), findsNothing);
    expect(find.text('离校请假'), findsNothing);
    api.catalogError = false;
    api.forms = {};
    await tester.tap(find.text(l.retry));
    await tester.pumpAndSettle();
    expect(find.text(l.serviceHallNoForms), findsOneWidget);
    expect(find.text(l.serviceHallUnavailable), findsNothing);
    expect(find.text(l.serviceHallMyAppsTitle), findsOneWidget);

    auth.changeLogin(false);
    await tester.pumpAndSettle();
    api.forms = {'350': '离校请假'};
    auth.changeLogin(true);
    await tester.pumpAndSettle();
    expect(api.catalogCalls, 3);
    expect(find.text('离校请假'), findsOneWidget);
    expect(find.text(l.serviceHallUnavailable), findsNothing);
    await tester.tap(find.text('离校请假'));
    await tester.pumpAndSettle();
    expect(find.text(l.leaveSubmit), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(l.serviceHallOpenOfficial), findsNothing);
  });

  testWidgets('350 在目录加载后停用，start-info 先报错也不能回退到可提交表单', (tester) async {
    api.forms = {'350': '离校请假'};
    final l = await openHall(tester);
    api.disabled = true;
    await tester.tap(find.text('离校请假'));
    await tester.pumpAndSettle();
    expect(find.text(l.serviceFormDisabled), findsOneWidget);
    expect(find.text(l.serviceFormSchemaFailed), findsNothing);
    expect(find.text(l.leaveSubmit), findsNothing);
    expect(find.text(l.retry), findsNothing);
    await tester.tap(find.text(l.back));
    await tester.pumpAndSettle();
    expect(find.text(l.serviceHallUnavailable), findsOneWidget);
    final tile = tester.widget<ListTile>(find.widgetWithText(ListTile, '离校请假'));
    expect(tile.enabled, isFalse);
    expect(api.catalogCalls, 1);
    expect(tester.takeException(), isNull);
  });
}
