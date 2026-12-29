import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:bugaoshan/scu_backend/core/cookie_client.dart';
import 'package:bugaoshan/scu_backend/core/scu_auth.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_auth.dart';
import 'package:bugaoshan/utils/app_logger.dart';

/// 可切换 CookieClient 的假 ScuAuth（与 wfw_auth_test 同模式）。
class _FakeScuAuth extends ScuAuth {
  _FakeScuAuth(super.prefs, {required super.logger});

  @override
  Future<CookieClient> getClient() async => CookieClient();
}

/// 假 ServiceAuth：getClient 依次返回预置的 CookieClient，
/// invalidate 计数（验证 retryOnUnauthenticated 只重试一次）。
class _FakeServiceAuth extends ServiceAuth {
  _FakeServiceAuth(super.scuAuth, this._clients);

  final List<CookieClient> _clients;
  int getClientCalls = 0;
  int invalidations = 0;

  @override
  Future<CookieClient> getClient() async {
    final i = getClientCalls < _clients.length
        ? getClientCalls
        : _clients.length - 1;
    getClientCalls++;
    return _clients[i];
  }

  @override
  void invalidate() {
    invalidations++;
  }
}

void main() {
  late SharedPreferences prefs;
  late AppLogger logger;

  setUp(() async {
    await getIt.reset();
    logger = AppLogger();
    getIt.registerSingleton<AppLogger>(logger);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() async {
    await getIt.reset();
  });

  (_FakeServiceAuth, ServiceApiService) makeService(
    List<CookieClient> clients,
  ) {
    final scuAuth = _FakeScuAuth(prefs, logger: logger);
    final auth = _FakeServiceAuth(scuAuth, clients);
    return (auth, ServiceApiService(auth));
  }

  http.Response jsonResponse(Map<String, dynamic> body, http.Request req) {
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
      request: req,
    );
  }

  for (final status in [500, 403]) {
    test('HTTP $status 的非 JSON 响应保留脱敏标题但不记录正文', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => http.Response(
            '<html><title>WAF blocked password&#61;private-secret</title><body>private response payload</body></html>',
            status,
            request: request,
          ),
        ),
      );
      final (auth, service) = makeService([client]);
      await expectLater(
        service.fetchFormSchema('350'),
        throwsA(
          status == 403
              ? isA<UnauthenticatedException>()
              : isA<FormatException>(),
        ),
      );
      final exported = logger.exportToText();
      expect(exported, contains('title=WAF blocked'));
      expect(exported, isNot(contains('private-secret')));
      expect(exported, isNot(contains('private response payload')));
      expect(auth.getClientCalls, status == 403 ? 2 : 1);
    });
  }

  group('fetchFormCatalog', () {
    test('只读学校目录，按返回总数翻页，保留下线状态，排除外链、预约和测试项', () async {
      final pages = <String>[];
      final client = CookieClient(
        inner: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/apps/service-list');
          expect(request.url.queryParameters['identity'], '42');
          final page = request.url.queryParameters['p']!;
          pages.add(page);
          return jsonResponse({
            'e': '0',
            'd': {
              'total': '11',
              'data': page == '1'
                  ? [
                      {'id': 350, 'name': '离校请假', 'type': 1, 'is_online': '2'},
                      {'id': 337, 'name': '外链', 'type': 4},
                      {'id': 356, 'name': '外部资源', 'source_type': 1, 'type': 1},
                      {
                        'is_folder': 1,
                        'is_online': 2,
                        'apps': [
                          {
                            'id': 529,
                            'name': '办理证明',
                            'type': 1,
                            'is_online': 0,
                          },
                          {'id': 530, 'name': '测试入口', 'type': 1},
                        ],
                      },
                    ]
                  : [
                      {
                        'id': '447',
                        'name': '学生不在校请假',
                        'type': '1',
                        'is_online': 0,
                      },
                      {'id': 0, 'name': '无效', 'type': 1},
                      {'id': 9, 'name': '测试云打印', 'type': 1},
                      {'id': 10, 'name': '场地预约', 'type': 1},
                      {'id': 11, 'name': 'TEST', 'type': 1},
                      {'id': 431, 'name': '信息录入', 'type': 1},
                      {
                        'is_folder': 1,
                        'apps': [
                          {'id': 357, 'name': '留校登记', 'type': 1},
                          {
                            'id': 580,
                            'name': '下学期登记',
                            'type': 1,
                            'is_online': 2,
                          },
                          {
                            'id': 581,
                            'name': '场地预约',
                            'type': 1,
                            'is_online': 2,
                          },
                          {'id': 582, 'name': '外链', 'type': 4, 'is_online': 2},
                        ],
                      },
                    ],
            },
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      expect(await service.fetchFormCatalog(), [
        (appId: '350', title: '离校请假', available: false),
        (appId: '529', title: '办理证明', available: false),
        (appId: '447', title: '学生不在校请假', available: true),
        (appId: '431', title: '信息录入', available: true),
        (appId: '357', title: '留校登记', available: true),
        (appId: '580', title: '下学期登记', available: false),
      ]);
      expect(pages, ['1', '2']);
    });

    test('研究生模式按硕士和博士角色分别查询，重复事项保留可在线办理的入口', () async {
      final identities = <String>[];
      final client = CookieClient(
        inner: MockClient((request) async {
          final identity = request.url.queryParameters['identity']!;
          identities.add(identity);
          final masters = identity == '431';
          return jsonResponse({
            'e': 0,
            'd': {
              'total': 2,
              'data': [
                {
                  'id': masters ? 1 : 2,
                  'name': masters ? '硕士事项' : '博士事项',
                  'type': 1,
                },
                {
                  'id': 3,
                  'name': '共同事项',
                  'type': 1,
                  'is_online': masters ? 2 : 0,
                },
              ],
            },
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      final catalog = await service.fetchFormCatalog(
        studentType: StudentType.graduate,
      );
      expect(identities, unorderedEquals(['431', '432']));
      expect(catalog, [
        (appId: '1', title: '硕士事项', available: true),
        (appId: '3', title: '共同事项', available: true),
        (appId: '2', title: '博士事项', available: true),
      ]);
    });

    test('异常响应不能当作空目录', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({
            'e': 0,
            'd': {'data': null},
          }, request),
        ),
      );
      final (_, service) = makeService([client]);
      await expectLater(
        service.fetchFormCatalog(),
        throwsA(isA<ServiceException>()),
      );
    });
  });

  group('fetchFormSchema', () {
    test('appId 参数化：请求带对应 app_id 并解析 auth/data', () async {
      final requests = <http.Request>[];
      final client = CookieClient(
        inner: MockClient((request) async {
          requests.add(request);
          return jsonResponse({
            'e': 0,
            'm': '操作成功',
            'd': {
              'currform': [1500],
              'auth': {
                '1500': {'Radio_1': 'require'},
              },
              'data': {
                '1500': {'User_1': '张三'},
              },
            },
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      final def = await service.fetchFormSchema('337');

      expect(requests.single.url.queryParameters['app_id'], '337');
      expect(def.currform, [1500]);
      expect(def.auth, {'Radio_1': 'require'});
      expect(def.data, {'User_1': '张三'});
    });

    test('e:10042 视为未登录，invalidate 后重试一次', () async {
      final expired = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({'e': 10042, 'm': '未登录'}, request),
        ),
      );
      final ok = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({
            'e': 0,
            'd': {
              'currform': [1419],
              'auth': {'1419': <String, String>{}},
              'data': {'1419': <String, String>{}},
            },
          }, request),
        ),
      );
      final (auth, service) = makeService([expired, ok]);

      final def = await service.fetchFormSchema('350');
      expect(def.currform, [1419]);
      expect(auth.getClientCalls, 2);
      expect(auth.invalidations, 1);
    });

    test('未启用的事项不触发重新登录或重试', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async =>
              jsonResponse({'e': 1, 'm': '应用未启用', 'd': []}, request),
        ),
      );
      final (auth, service) = makeService([client]);
      await expectLater(
        service.fetchFormSchema('350'),
        throwsA(isA<ServiceMatterDisabledException>()),
      );
      expect(auth.getClientCalls, 1);
      expect(auth.invalidations, 0);
    });

    test('e!=0 业务错误抛 ServiceException', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({'e': 1, 'm': '事项已下架'}, request),
        ),
      );
      final (_, service) = makeService([client]);
      await expectLater(
        service.fetchFormSchema('350'),
        throwsA(isA<ServiceException>()),
      );
    });
  });

  group('fetchStartInfo / fetchFormPlugins', () {
    test('fetchStartInfo 返回原始 d 字段', () async {
      final requests = <http.Request>[];
      final client = CookieClient(
        inner: MockClient((request) async {
          requests.add(request);
          return jsonResponse({
            'e': 0,
            'd': {
              'bpmn_id': '123',
              'form': [
                {'form_id': 1419, 'version_id': 2357, 'plugins': '{}'},
              ],
            },
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      final d = await service.fetchStartInfo('356');
      expect(requests.single.url.queryParameters['app_id'], '356');
      expect(d['bpmn_id'], '123');
      expect((d['form'] as List).single['form_id'], 1419);
    });

    test('fetchFormPlugins 带 bpmn_id 与 form id（参数与前端一致）', () async {
      final requests = <http.Request>[];
      final client = CookieClient(
        inner: MockClient((request) async {
          requests.add(request);
          return jsonResponse({
            'e': 0,
            'd': {'plugins': '{"plugins":[]}'},
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      final d = await service.fetchFormPlugins(
        bpmnId: '3577',
        formId: '1419',
        starterDepartId: '395876',
      );
      final qp = requests.single.url.queryParameters;
      // 被动抓包确认的前端参数形态：
      // get-formv?id=1419&bpmn_id=3577&sess_id=0&report_id=0&agent_uid=&starter_depart_id=395876
      expect(qp['id'], '1419');
      expect(qp['bpmn_id'], '3577');
      expect(qp['sess_id'], '0');
      expect(qp['report_id'], '0');
      expect(qp['agent_uid'], '');
      expect(qp['starter_depart_id'], '395876');
      expect(d['plugins'], '{"plugins":[]}');
    });
  });

  group('fetchDataSourceValue', () {
    test('按插件配置组装请求体并返回原始 d（含多列 list 对象）', () async {
      String? body;
      final client = CookieClient(
        inner: MockClient((request) async {
          body = request.body;
          return jsonResponse({
            'e': 0,
            'm': '操作成功',
            'd': {'list': '张美成'},
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      final d = await service.fetchDataSourceValue(
        appId: '350',
        ref: const ServiceDataSourceRef(
          id: '8',
          formVersionId: '2357',
          component: 'DataSource_85',
          formId: '1419',
          configure: {'college': 'auto'},
        ),
      );
      // 单值数据源：d.list 为字符串（真实响应形态）
      expect(d, {'list': '张美成'});
      final params = Uri.splitQueryString(body!);
      expect(params['id'], '8');
      expect(params['app_id'], '350');
      expect(params['form_version_id'], '2357');
      expect(params['component'], 'DataSource_85');
      expect(params['params[formId]'], '1419');
      expect(params['params[pluginKey]'], 'DataSource_85');
      expect(params['configure[college]'], 'auto');
    });

    test('多列数据源的 list 对象原样带出（337 年级和返校日期）', () async {
      final client = CookieClient(
        inner: MockClient((request) async {
          return jsonResponse({
            'e': 0,
            'm': '操作成功',
            'd': {
              'list': {'grade': '2023', 'back_date': ''},
            },
          }, request);
        }),
      );
      final (_, service) = makeService([client]);
      final d = await service.fetchDataSourceValue(
        appId: '337',
        ref: const ServiceDataSourceRef(
          id: '11',
          formVersionId: '2282',
          component: 'DataSource_163',
          formId: '1396',
          resultKey: 'setplugin',
          mapConfig: {'User_156': 'grade', 'Input_162': 'back_date'},
        ),
      );
      expect(d?['list'], {'grade': '2023', 'back_date': ''});
    });
  });

  test('CountryV2 字典保留前导零和数字 id，忽略脏数据', () async {
    final (_, service) = makeService([
      CookieClient(
        inner: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/country/search');
          return jsonResponse({
            'e': 0,
            'd': [
              {'id': 156, 'name': '中国'},
              {'id': '036', 'name': '澳大利亚'},
              {},
              null,
            ],
          }, request);
        }),
      ),
    ]);
    final countries = await service.fetchCountries();
    expect(countries.map((c) => c.id), [156, '036']);
  });

  test('关联选项按网页的表单索引编码，不覆盖组件和表单编号', () async {
    final (_, service) = makeService([
      CookieClient(
        inner: MockClient((request) async {
          final params = Uri.splitQueryString(request.body);
          expect(params['params[parent][0][value]'], '1');
          expect(params['params[parent][0][name]'], '甲');
          expect(params['params[pluginKey]'], 'DataSource_1');
          return jsonResponse({
            'e': 0,
            'd': {'list': {}},
          }, request);
        }),
      ),
    ]);
    await service.fetchDataSourceValue(
      appId: '101',
      ref: const ServiceDataSourceRef(
        id: '1',
        formId: '11',
        formVersionId: '22',
        component: 'DataSource_1',
      ),
      arguments: {
        'parent': [
          {'name': '甲', 'value': '1'},
        ],
        'pluginKey': 'bad',
      },
    );
  });

  test('提交传输异常或响应为空时不会自动重放', () async {
    for (final empty in [true, false]) {
      var sent = 0;
      final (_, service) = makeService([
        CookieClient(
          inner: MockClient((request) async {
            sent++;
            if (empty) return http.Response('', 200, request: request);
            throw http.ClientException('lost response');
          }),
          innerFactory: () => throw StateError('unexpected retry'),
        ),
      ]);
      await expectLater(
        service.submitMatter('447', {'1514': {}}),
        throwsA(isA<Exception>()),
      );
      expect(sent, 1);
    }
  });

  group('submitMatter', () {
    test('data JSON 含参数化的 app_id 与 form_data', () async {
      String? body;
      final client = CookieClient(
        inner: MockClient((request) async {
          body = request.body;
          return jsonResponse({'e': 0, 'm': '操作成功', 'd': {}}, request);
        }),
      );
      final (_, service) = makeService([client]);
      await service.submitMatter('357', {
        '1500': {
          'Radio_1': {'value': '1', 'name': '选项'},
        },
      }, starterDepartId: '123');
      final params = Uri.splitQueryString(body!);
      expect(params['step'], '0');
      expect(params['starter_depart_id'], '123');
      final data = jsonDecode(params['data']!) as Map<String, dynamic>;
      expect(data['app_id'], '357');
      expect(data['node_id'], '');
      expect(data['userview'], 1);
      expect(data['form_data'], {
        '1500': {
          'Radio_1': {'value': '1', 'name': '选项'},
        },
      });
    });

    test('e!=0 抛 ServiceException 且不重试', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({'e': 10043, 'm': '校验失败'}, request),
        ),
      );
      final (auth, service) = makeService([client]);
      await expectLater(
        service.submitMatter('350', {'1419': {}}),
        throwsA(
          isA<ServiceSubmitException>()
              .having((e) => e.serverMessage, 'serverMessage', '校验失败')
              .having((e) => e.toString(), 'toString', isNot(contains('校验失败'))),
        ),
      );
      expect(auth.getClientCalls, 1);
      expect(auth.invalidations, 0);
    });

    test('e=10100 含 nodes 抛 ServiceApproverRequiredException', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({
            'e': 10100,
            'm': '流程需要指定审批人',
            'd': {
              'nodes': [
                {
                  'node_key': 'Activity_1',
                  'subprocessIndex': '0',
                  'node_name': '辅导员审核',
                  'special_approver': true,
                  'sms_permit': 2,
                  'limitNumber': true,
                  'minNumber': 1,
                  'maxNumber': 1,
                  'users': [
                    {'uid': 'u1', 'name': '张老师', 'depart_name': '计算机学院'},
                    {'uid': 'u2', 'name': '李老师', 'depart_name': '计算机学院'},
                  ],
                },
              ],
            },
          }, request),
        ),
      );
      final (auth, service) = makeService([client]);
      await expectLater(
        service.submitMatter('447', {'1514': {}}),
        throwsA(
          isA<ServiceApproverRequiredException>()
              .having((e) => e.serverMessage, 'serverMessage', '流程需要指定审批人')
              .having((e) => e.toString(), 'toString', isNot(contains('流程需要指定审批人')))
              .having((e) => e.nodes.length, 'nodes.length', 1)
              .having((e) => e.nodes.first.nodeKey, 'nodeKey', 'Activity_1')
              .having((e) => e.nodes.first.subprocessIndex, 'subprocessIndex', '0')
              .having((e) => e.nodes.first.selectable, 'selectable', isTrue)
              .having((e) => e.nodes.first.smsPermit, 'smsPermit', 2)
              .having((e) => e.nodes.first.users.length, 'users.length', 2),
        ),
      );
      expect(auth.getClientCalls, 1);
      expect(auth.invalidations, 0);
    });

    test('带 specialApprovers 提交时编码 data.special_approver', () async {
      http.Request? captured;
      final client = CookieClient(
        inner: MockClient((request) async {
          captured = request;
          return jsonResponse({'e': 0, 'd': {}}, request);
        }),
      );
      final (_, service) = makeService([client]);
      await service.submitMatter(
        '447',
        {'1514': {'Input_1': 'ok'}},
        starterDepartId: '395876',
        specialApprovers: const [
          ServiceApproverSelection(
            nodeKey: 'Activity_1',
            subprocessIndex: '0',
            uids: ['u1'],
            smsSend: 1,
          ),
        ],
      );
      final params = Uri.splitQueryString(captured!.body);
      final data = jsonDecode(params['data']!) as Map<String, dynamic>;
      expect(data['special_approver'], [
        {
          'node_key': 'Activity_1',
          'subprocessIndex': '0',
          'uids': ['u1'],
          'sms_send': 1,
        },
      ]);
    });
  });

  group('uploadAttachment', () {
    test('解析双 JSON 包裹响应并组装下载链接', () async {
      http.MultipartRequest? captured;
      final client = CookieClient(
        inner: MockClient.streaming((request, body) async {
          if (request is http.MultipartRequest) captured = request;
          final resp = http.StreamedResponse(
            Stream.value(
              utf8.encode(
                // 真实接口可能返回 "JSON 字符串包裹的 JSON"
                jsonEncode(
                  jsonEncode({
                    'url': '/upload/1.png',
                    'original': '图片1.png',
                    'state': 'SUCCESS',
                    'id': 1774464,
                  }),
                ),
              ),
            ),
            200,
          );
          return resp;
        }),
      );
      final (_, service) = makeService([client]);
      // 写一个临时图片文件
      final tmp = File(
        '${Directory.systemTemp.path}/service_api_test_upload.png',
      );
      await tmp.writeAsBytes([0x89, 0x50, 0x4E, 0x47]);
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete();
      });

      final attachment = await service.uploadAttachment(tmp, appId: '337');
      expect(attachment.id, '1774464');
      expect(attachment.name, '图片1.png');
      expect(
        attachment.url,
        'https://service.scu.edu.cn/site/attach/auth-download?file_id=1774464',
      );
      expect(captured, isNotNull);
      // Referer 带参数化 appId
      expect(captured!.headers['Referer'], contains('id=337'));
      expect(captured!.url.queryParameters['category'], 'all');
      await service.uploadAttachment(tmp, appId: '447', imageOnly: true);
      expect(captured!.url.queryParameters, {'category': 'image'});
      expect(captured!.headers['Referer'], contains('id=447'));
    });
  });

  group('fetchStarterDepartId', () {
    test('真实响应形态：depart 列表中 select==1 项的 college', () async {
      // 对照 test/fixtures/service_capture.json 的 select-department app=350
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({
            'e': 0,
            'm': '操作成功',
            'd': {
              'depart': [
                {
                  'id': 174694623,
                  'uid': 432883,
                  'number': '2023141460081',
                  'college': 395876,
                  'identity': 'student',
                  'select': 1,
                  'college_name': '计算机学院（软件学院）',
                },
              ],
              'tip': 0,
            },
          }, request),
        ),
      );
      final (_, service) = makeService([client]);
      // 前端实际使用 college（395876），而非关系 id（174694623）
      expect(await service.fetchStarterDepartId('350'), '395876');
    });

    test('从多种响应结构提取部门 id', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({
            'e': 0,
            'd': {
              'list': [
                {'id': '395876', 'name': '计算机学院'},
              ],
            },
          }, request),
        ),
      );
      final (_, service) = makeService([client]);
      expect(await service.fetchStarterDepartId('350'), '395876');
    });

    test('解析不出时返回 null（调用方回退默认值）', () async {
      final client = CookieClient(
        inner: MockClient(
          (request) async => jsonResponse({'e': 0, 'd': {}}, request),
        ),
      );
      final (_, service) = makeService([client]);
      expect(await service.fetchStarterDepartId('350'), isNull);
    });
  });
}
