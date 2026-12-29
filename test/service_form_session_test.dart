import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_form_session.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/engine/service_form_controller.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/service_quickjs.dart';

class _Request {
  final ServiceDataSourceRef ref;
  final Map<String, Object?> arguments;
  final response = Completer<Map<String, dynamic>?>();
  _Request(this.ref, this.arguments);
  void complete(Object? value) => response.complete({'list': value});
}

class _Api implements ServiceApiService {
  final requests = <_Request>[];

  @override
  Future<Map<String, dynamic>?> fetchDataSourceValue({
    required String appId,
    required ServiceDataSourceRef ref,
    Map<String, Object?> arguments = const {},
    String starterDepartId = '',
  }) {
    expect(appId, 'demo');
    expect(starterDepartId, 'dept');
    final request = _Request(ref, arguments);
    requests.add(request);
    return request.response.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('unexpected request');
}

Map<String, dynamic> _source(String target, [String? input, String? second]) =>
    {
      'sourceid': 1,
      'resultKey': target,
      'conditions': [
        if (input != null) {'key': 'parent', 'type': 1, 'value': input},
        if (second != null) {'key': 'other', 'type': 1, 'value': second},
      ],
    };

ServiceFormController _form({
  String id = '1',
  Map<String, dynamic> data = const {},
  Map<String, Map<String, dynamic>>? sources,
  Map<String, String> auth = const {},
}) {
  // 服务端展示顺序故意和取数顺序相反。
  final fields = <String, Map<String, dynamic>>{
    'Input_1': {},
    'Input_2': {},
    'Input_3': {},
    'Input_4': {},
    ...?sources,
    if (sources == null) ...{
      'DataSource_3': _source('Input_3', 'Input_2'),
      'DataSource_2': _source('Input_2', 'Input_1'),
    },
  };
  final c = ServiceFormController(
    ServiceFormSchema(
      appId: 'demo',
      formId: id,
      plugins: [
        for (final entry in fields.entries)
          ServiceFormPlugin.fromJson({
            'key': entry.key,
            'attr': {'data': entry.value},
          }, formId: id),
      ],
      auth: {for (final key in fields.keys) key: 'writable', ...auth},
      data: data,
    ),
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  late _Api api;
  late ServiceFormSession session;
  void open(List<ServiceFormController> forms) {
    session = ServiceFormSession(
      api: api,
      forms: forms,
      starterDepartId: 'dept',
    )..prefill();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    api = _Api();
  });
  tearDown(() async => getIt.reset());

  test('预填和用户改值都按依赖顺序回填，清空父项同时移除旧提交值', () {
    fakeAsync((time) {
      final form = _form(data: {'Input_1': '甲'});
      open([form]);
      expect(session.prefilling, isTrue);
      expect(api.requests.single.arguments, {'parent': '甲'});
      api.requests.single.complete('乙');
      time.flushMicrotasks();
      expect(api.requests.last.arguments, {'parent': '乙'});
      expect(session.canSubmit, isFalse);
      api.requests.last.complete('丙');
      time.flushMicrotasks();
      expect(form.values['Input_3'], '丙');
      expect(session.canSubmit, isTrue);

      session.change(form, 'Input_1', '新甲');
      expect(session.prefilling, isFalse);
      expect(session.pending, isTrue);
      expect(form.values, {'Input_1': '新甲'});
      api.requests.last.complete('新乙');
      time.flushMicrotasks();
      expect(api.requests.last.arguments, {'parent': '新乙'});
      api.requests.last.complete('新丙');
      time.flushMicrotasks();
      expect(form.buildFormFields()['Input_3'], '新丙');

      session.change(form, 'Input_1', '');
      expect(api.requests, hasLength(4));
      expect(
        form.buildFormFields().keys,
        unorderedEquals(['Input_1', 'Input_4']),
      );
      expect(session.pending, isFalse);
      session.dispose();
    });
  });

  test('快速切换时旧响应不能结束新请求或覆盖下游，销毁后不再取数', () {
    fakeAsync((time) {
      final form = _form();
      open([form]);
      session.change(form, 'Input_1', '旧');
      session.change(form, 'Input_1', '新');
      api.requests.first.complete('已过期');
      time.flushMicrotasks();
      expect(session.pending, isTrue);
      expect(form.values['Input_2'], isNull);
      expect(api.requests, hasLength(2));
      api.requests.last.complete('新乙');
      time.flushMicrotasks();
      final staleChild = api.requests.last;
      session.change(form, 'Input_1', '第三次');
      staleChild.complete('过期下游');
      time.flushMicrotasks();
      expect(form.values['Input_3'], isNull);
      session.dispose();
      api.requests.last.complete('已退出');
      time.flushMicrotasks();
      expect(form.values, {'Input_1': '第三次'});
      expect(api.requests, hasLength(4));
    });
  });

  test('同名字段跨表隔离，失败只重试相应表单及其下游', () {
    fakeAsync((time) {
      final a = _form(data: {'Input_1': '一'});
      final b = _form(id: '2', data: {'Input_1': '二'});
      open([a, b]);
      api.requests[0].response.complete(null);
      api.requests[1].complete('二乙');
      time.flushMicrotasks();
      expect(api.requests.last.ref.formId, '2');
      api.requests.last.complete('二丙');
      time.flushMicrotasks();
      expect(session.failed, isTrue);
      expect(session.pending, isFalse);
      expect(b.values['Input_3'], '二丙');
      session.retrySources();
      expect(api.requests, hasLength(4));
      expect(api.requests.last.ref.formId, '1');
      api.requests.last.complete('一乙');
      time.flushMicrotasks();
      expect(api.requests.last.arguments, {'parent': '一乙'});
      api.requests.last.complete('一丙');
      time.flushMicrotasks();
      expect(a.values['Input_3'], '一丙');
      expect(session.failed, isFalse);
      expect(session.pending, isFalse);
      session.dispose();
    });
  });

  test('辅助取数失败后，手动补全的必填字段仍在提交体内', () {
    fakeAsync((time) {
      final form = _form(
        sources: {'DataSource_1': _source('Input_1')},
        auth: {'Input_1': 'require'},
      );
      open([form]);
      api.requests.single.response.complete(null);
      time.flushMicrotasks();
      expect(session.failed, isTrue);
      expect(form.validate()?.fieldKey, 'Input_1');
      session.change(form, 'Input_1', '手动补全');
      expect(form.validate(), isNull);
      final fields = form.buildFormFields();
      expect(fields['Input_1'], '手动补全');
      expect(fields.containsKey('DataSource_1'), isFalse);
      session.dispose();
    });
  });

  test('独立上游并行，汇合节点等待全部上游且只执行一次', () {
    fakeAsync((time) {
      final form = _form(
        sources: {
          'DataSource_4': _source('Input_4', 'Input_2', 'Input_3'),
          'DataSource_2': _source('Input_2', 'Input_1'),
          'DataSource_3': _source('Input_3', 'Input_1'),
        },
      );
      open([form]);
      session.change(form, 'Input_1', '甲');
      expect(api.requests, hasLength(2));
      api.requests.last.complete('丙');
      time.flushMicrotasks();
      expect(api.requests, hasLength(2));
      api.requests.first.complete('乙');
      time.flushMicrotasks();
      expect(api.requests, hasLength(3));
      expect(api.requests.last.arguments, {'parent': '乙', 'other': '丙'});
      api.requests.last.complete('丁');
      time.flushMicrotasks();
      expect(form.values['Input_4'], '丁');
      session.dispose();
    });
  });

  test('循环依赖保留表单内容供预览，禁用原生办理', () {
    final form = _form(
      sources: {
        'DataSource_1': _source('Input_1', 'Input_2'),
        'DataSource_2': _source('Input_2', 'Input_1'),
      },
    );
    expect(form.schema.supportsNativeForm, isFalse);
    expect(
      form.schema.unsupportedKeys,
      containsAll(['DataSource_1', 'DataSource_2']),
    );
    expect(form.displayPlugins, hasLength(4));
  });

  testWithQuickJs('回填引发规则清空时，在途的关联请求一并失效', () {
    fakeAsync((time) {
      final form = _form(
        data: {'Input_1': '原值'},
        sources: {
          'DataSource_2': _source('Input_2', 'Input_1'),
          'DataSource_3': _source('Input_3'),
          'ShowHide_4': {
            'conditions': [
              {'expression': "{p_Input_3}=='隐藏'"},
            ],
            'controls': [
              {
                'conkey': 0,
                'setInfo': {
                  'isShow': 0,
                  'isEmpty': 1,
                  'plugins': ['Input_1'],
                },
              },
            ],
          },
        },
      );
      open([form]);
      expect(api.requests, hasLength(2));
      api.requests.last.complete('隐藏');
      time.flushMicrotasks();
      expect(session.pending, isFalse);
      expect(form.values['Input_1'], isNull);
      api.requests.first.complete('过期');
      time.flushMicrotasks();
      expect(form.values['Input_2'], isNull);
      session.dispose();
    });
  });
}
