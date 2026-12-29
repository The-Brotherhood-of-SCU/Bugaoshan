import 'dart:convert';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/engine/service_form_controller.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_form_models.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:bugaoshan/widgets/common/service_region_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/service_quickjs.dart';

Map<String, dynamic> _plugin(
  String type, [
  Map<String, dynamic> data = const {},
]) => {
  'type': type,
  'attr': {'data': data},
};

Map<String, dynamic> _action(int condition, String target, bool show) => {
  'conkey': condition,
  'setInfo': {
    'plugins': [target],
    'isShow': show ? 1 : 0,
    'isRequired': show ? 1 : 0,
    'isEmpty': show ? 2 : 1,
  },
};

ServiceFormController _controller(
  Map<String, dynamic> plugins, {
  String app = '900',
  int form = 777,
  Map<String, String> auth = const {},
  Map<String, dynamic> data = const {},
}) {
  final c = ServiceFormController(
    ServiceFormSchema.build(
      appId: app,
      formvD: {
        'id': form,
        'form_version_id': 1,
        'plugins': jsonEncode({'plugins': plugins}),
      },
      startData: ServiceFormDefinition.fromJson({
        'currform': [form],
        'auth': {
          '$form': {for (final k in plugins.keys) k: 'writable', ...auth},
        },
        'data': {'$form': data},
      }),
    ),
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
  });
  tearDown(() async => getIt.reset());

  testWithQuickJs('447 真实字段形态：校历日期、国家和地区、其他原因、证明图片及两类预填', () {
    final dates = {
      'datetype': 'date',
      'disableType': 'absolute',
      'beforeTime': '2025-12-31T16:00:00.000Z',
      'laterTime': '2026-12-30T16:00:00.000Z',
    };
    final c = _controller(
      {
        'User_24': _plugin('dUser', {'ischange': '否'}),
        'User_156': _plugin('dUser', {'ischange': '是'}),
        'Input_157': _plugin('dInput'),
        'DataSource_163': _plugin('dDataSource', {
          'sourceid': 11,
          'resultKey': 'setplugin',
          'mapConfig': {
            'User_156': {'key': 'grade'},
          },
        }),
        'DataSource_139': _plugin('dDataSource', {
          'sourceid': 8,
          'resultKey': 'Input_157',
        }),
        'Calendar_196': _plugin('dCalendar', dates),
        'Calendar_86': _plugin('dCalendar', dates),
        'SelectV2_186': _plugin('dSelectV2', {
          'options': [
            {'value': '1', 'name': '校外实习'},
            {'value': '5', 'name': '其他原因'},
          ],
        }),
        'Input_188': _plugin('dInput'),
        'CountryV2_192': _plugin('dCountryV2', {
          'multiple': false,
          'hideCountry': [344, 446, 158],
        }),
        'Region_105': _plugin('dRegion', {'limitval': '2', 'verifyFull': true}),
        'Ximage_181': _plugin('dXImage', {
          'maxNum': '5',
          'size': 10,
          'islimit': true,
          'Haslimit': ['jpg', 'png'],
        }),
        'ShowHide_197': _plugin('dShowHide', {
          'conditions': {
            '0': {'expression': 'true'},
            '1': {'expression': "{p_CountryV2_192}=='中国'"},
          },
          'controls': [
            _action(0, 'Region_105', false),
            _action(1, 'Region_105', true),
          ],
        }),
        'ShowHide_189': _plugin('dShowHide', {
          'conditions': [
            {'expression': 'true'},
            {'expression': '{p_SelectV2_186}[0].value==5'},
          ],
          'controls': [
            _action(0, 'Input_188', false),
            _action(1, 'Input_188', true),
          ],
        }),
      },
      app: '447',
      form: 1514,
      auth: {
        'User_24': 'require',
        'User_156': 'require',
        'Input_157': 'front_readonly',
        'CountryV2_192': 'require',
        'Ximage_181': 'require',
        'Calendar_86': 'require',
        'Calendar_196': 'require',
        'SelectV2_186': 'require',
      },
      data: {'User_24': '示例', 'Calendar_196': '2025-12-31T16:00:00.000Z'},
    );
    ServiceFormPlugin field(String key) => c.schema.pluginByKey(key)!;
    expect(c.schema.supportsNativeForm, isTrue);
    expect(c.values['Calendar_196'], DateTime(2026));
    expect(field('Calendar_196').lastDate, DateTime(2026, 12, 31));
    c.applyDataSourceValue(field('DataSource_163'), {'grade': '2026'});
    c.applyDataSourceValue(field('DataSource_139'), '辅导员示例');
    c.setValue('Calendar_86', DateTime(2027));
    expect(c.validate()!.kind, ServiceValidationKind.dateRange);
    c.setValue('Calendar_86', DateTime(2026, 12, 31));
    c.setValue('SelectV2_186', '5');
    expect(c.validate()!.fieldKey, 'Input_188');
    c.setValue('Input_188', '示例原因');
    expect(c.validate()!.fieldKey, 'CountryV2_192');
    expect(
      field(
        'CountryV2_192',
      ).allowsCountry(ServiceCountry.tryParse({'id': '344', 'name': '被隐藏'})!),
      isFalse,
    );
    c.setValue(
      'CountryV2_192',
      ServiceCountry.tryParse({'id': 156, 'name': '中国'}),
    );
    expect(c.validate()!.fieldKey, 'Region_105');
    const city = ServiceRegionNode(label: '成都市', value: '510100');
    const province = ServiceRegionNode(
      label: '四川省',
      value: '510000',
      children: [city],
    );
    c.setValue('Region_105', const ServiceRegionSelection(province: province));
    expect(c.validate()!.fieldKey, 'Region_105');
    c.setValue(
      'Region_105',
      const ServiceRegionSelection(
        province: province,
        city: city,
        details: '不应上传',
      ),
    );
    expect(c.validate()!.fieldKey, 'Ximage_181');
    const image = ServiceAttachment(
      name: 'demo.jpg',
      url: 'https://example.invalid/demo',
      id: '7',
    );
    c.setValue('Ximage_181', [image]);
    expect(c.validate(), isNull);
    final attachment = field('Ximage_181');
    expect(attachment.maxCount, 5);
    expect(attachment.acceptsImage('demo.JPG', 10 * 1024 * 1024), isTrue);
    expect(attachment.acceptsImage('demo.jpg', 10 * 1024 * 1024 + 1), isFalse);
    expect(attachment.acceptsImage('demo.pdf', 128), isFalse);
    final fields = c.buildFormData()['1514']!;
    expect(fields['User_156'], '2026');
    expect(fields['Input_157'], '辅导员示例');
    expect(fields['Calendar_86'], '2026-12-30T16:00:00.000Z');
    expect(fields['CountryV2_192'], [
      {'id': 156, 'name': '中国'},
    ]);
    expect(fields['Region_105']['address'], '四川省/成都市');
    expect(fields['Region_105']['details'], '');
    expect(fields['Ximage_181'], [image.url]);
    expect(fields['SelectV2_186'], [
      {'value': '5', 'name': '其他原因'},
    ]);
    c.setValue(
      'CountryV2_192',
      ServiceCountry.tryParse({'id': '036', 'name': '澳大利亚'}),
    );
    c.setValue('SelectV2_186', '1');
    expect(c.values.containsKey('Region_105'), isFalse);
    expect(c.values.containsKey('Input_188'), isFalse);
    expect(c.validate(), isNull);
    final updated = c.buildFormFields();
    expect(updated['Input_188'], '');
    expect(updated['Region_105'], '');
    expect(updated['CountryV2_192'], [
      {'id': '036', 'name': '澳大利亚'},
    ]);
  });

  testWithQuickJs('稀疏条件编号能同时命中多条控制指令，未授权插件不展示', () {
    final c = _controller(
      {
        'Radio_1': _plugin('dRadio', {
          'options': [
            {'value': 1, 'name': '是'},
          ],
        }),
        'Input_2': _plugin('dInput'),
        'Input_3': _plugin('dInput'),
        'ShowHide_4': _plugin('dShowHide', {
          'conditions': {
            '7': {'expression': '{p_Radio_1}==1'},
          },
          'controls': [
            _action(7, 'Input_2', true),
            _action(7, 'Input_3', false),
          ],
        }),
        'Future_5': _plugin('dFuture'),
      },
      auth: {'Future_5': 'forbidden'},
      data: {
        'Radio_1': {'value': '1', 'name': '是'},
      },
    );
    expect(c.schema.supportsNativeForm, isTrue);
    expect(c.isFieldRequired('Input_2'), isTrue);
    expect(c.isFieldVisible(c.schema.pluginByKey('Input_3')!), isFalse);
    expect(c.displayPlugins.map((p) => p.key), isNot(contains('Future_5')));
  });

  test('来自数据源的级联选项与写值分离，更换上级同时清空下游', () {
    Map<String, dynamic> source(String target, String? parent) =>
        _plugin('dDataSource', {
          'sourceid': 42,
          'resultKey': 'setplugin',
          'targetColumn': 1,
          'mapConfig': {
            target: {'key': 'rows', 'targetColumn': 2},
          },
          'conditions': [
            if (parent != null) {'key': 'parent', 'type': 1, 'value': parent},
          ],
        });
    final c = _controller({
      'SelectV2_1': _plugin('dSelectV2'),
      'SelectV2_2': _plugin('dSelectV2'),
      'SelectV2_3': _plugin('dSelectV2'),
      'DataSource_4': source('SelectV2_1', null),
      'DataSource_5': source('SelectV2_2', 'SelectV2_1'),
      'DataSource_6': source('SelectV2_3', 'SelectV2_2'),
    });
    final sources = c.schema.dataSourcePlugins;
    expect(c.schema.supportsNativeForm, isTrue);
    expect(c.sourceArguments(sources[1]), isNull);
    c.applyDataSourceValue(sources[0], {
      'rows': [
        {'name': '甲', 'value': 'a'},
        {'name': '乙', 'value': 'b'},
      ],
    });
    c.setValue('SelectV2_1', 'a');
    expect(c.sourceArguments(sources[1]), {
      'parent': [
        {'value': 'a', 'name': '甲'},
      ],
    });
    c.applyDataSourceValue(sources[1], {
      'rows': ['选项'],
    });
    c.setValue('SelectV2_2', '选项');
    c.setValue('SelectV2_1', 'b');
    expect(c.invalidateDependents('SelectV2_1'), [sources[1], sources[2]]);
    expect(c.sourceArguments(sources[2]), isNull);
    expect(
      c.displayPlugins.firstWhere((p) => p.key == 'SelectV2_2').options,
      isEmpty,
    );
    expect(c.buildFormFields()['SelectV2_1'], [
      {'value': 'b', 'name': '乙'},
    ]);
  });

  test('按元数据校验手机号，未知必填组件和任意脚本只能预览', () {
    final plugins = {
      'User_1': _plugin('dUser', {'ischange': '是'}),
      'Validate_2': _plugin('dValidate', {
        'type': 1,
        'validateKey': 'User_1',
        'method': 4,
        'alert': '检查手机号',
      }),
    };
    final c = _controller(plugins);
    c.setValue('User_1', '1');
    expect(c.validate()!.message, '检查手机号');
    c.setValue('User_1', '12345678901');
    expect(c.validate(), isNull);
    expect(
      _controller(
        {...plugins, 'Future_4': _plugin('dFuture')},
        auth: {'Future_4': 'require'},
      ).schema.supportsNativeForm,
      isFalse,
    );
    expect(
      _controller({
        ...plugins,
        'Validate_4': _plugin('dValidate', {
          'type': 2,
          'rule': '{f_unsupported}({p_Input_1})',
        }),
      }).schema.supportsNativeForm,
      isFalse,
    );
  });

  testWithQuickJs('自定义校验命中时显示规则提示', () {
    final c = _controller({
      'User_1': _plugin('dUser', {'ischange': '是'}),
      'Validate_3': _plugin('dValidate', {
        'type': 2,
        'rule': "{p_User_1}.indexOf('000')!=-1",
        'alert': '请核对',
      }),
    });
    c.setValue('User_1', '10000000000');
    expect(c.validate()!.message, '请核对');
    c.setValue('User_1', '12345678901');
    expect(c.validate(), isNull);
  });

  test('未知服务端函数即使处于短路分支也只能预览', () {
    for (final expression in [
      'true || {f_unsupported}()',
      'false && {f_unsupported}()',
      '{p_Input_1}=={f_unsupported}()',
      "false || {p_Input_1}.includes('x') && {f_unsupported}()",
    ]) {
      final c = _controller({
        'Input_1': _plugin('dInput'),
        'ShowHide_2': _plugin('dShowHide', {
          'conditions': [
            {'expression': expression},
          ],
          'controls': [_action(0, 'Input_1', false)],
        }),
        'Validate_3': _plugin('dValidate', {'type': 2, 'rule': expression}),
      });
      expect(
        c.schema.unsupportedKeys,
        containsAll(['ShowHide_2', 'Validate_3']),
      );
      expect(c.schema.supportsNativeForm, isFalse);
    }
  });

  testWithQuickJs('带逻辑运算符的字面量照常识别', () {
    expect(
      evalServiceShowHideExpression(
        "false || {p_Input_1}=='甲 || 乙 && 丙' && true",
        (_) => '甲 || 乙 && 丙',
      ),
      isTrue,
    );
    expect(
      evalServiceShowHideExpression('true || false && false', (_) => null),
      isTrue,
    );
  });

  testWithQuickJs('动态表单由同一 JS 引擎处理数值联动、必填、校验和清空', () {
    final c = _controller({
      'Input_1': _plugin('dNumericInput'),
      'Input_2': _plugin('dIntegerInput'),
      'Input_3': _plugin('dInput'),
      'ShowHide_4': _plugin('dShowHide', {
        'conditions': [
          {'expression': 'true'},
          {'expression': '({p_Input_1}+{p_Input_2}) * 2 > 100'},
        ],
        'controls': [_action(0, 'Input_3', false), _action(1, 'Input_3', true)],
      }),
      'Validate_5': _plugin('dValidate', {
        'type': 2,
        'validateKey': 'Input_3',
        'rule': '{p_Input_3}.length < 3',
        'alert': '至少三个字',
      }),
    });
    final details = c.schema.pluginByKey('Input_3')!;
    expect(c.canEdit, isTrue);
    c.setValues({'Input_1': '30', 'Input_2': '20'});
    expect(c.isFieldVisible(details), isFalse);
    c.setValue('Input_2', '21');
    expect(c.isFieldVisible(details), isTrue);
    expect(c.validate()?.kind, ServiceValidationKind.required);
    c.setValue('Input_3', '原因');
    expect(c.validate()?.message, '至少三个字');
    c.setValue('Input_3', '完整原因');
    expect(c.validate(), isNull);
    c.setValue('Input_1', '2');
    expect(c.values.containsKey('Input_3'), isFalse);
    expect(c.validate(), isNull);
  });

  testWithQuickJs('整批回填后按最终显隐清空，清空值继续影响下一条规则', () {
    final c = _controller(
      {
        'Input_1': _plugin('dInput'),
        'Input_2': _plugin('dInput'),
        'Input_3': _plugin('dInput'),
        'ShowHide_4': _plugin('dShowHide', {
          'conditions': [
            {'expression': "{p_Input_1}=='隐藏'"},
            {'expression': "{p_Input_2}==''"},
          ],
          'controls': [
            _action(0, 'Input_2', false),
            _action(1, 'Input_3', false),
          ],
        }),
      },
      data: {'Input_1': '显示', 'Input_2': '甲', 'Input_3': '乙'},
    );
    expect(c.values['Input_3'], '乙');
    expect(c.setValue('Input_1', '隐藏'), {'Input_1', 'Input_2', 'Input_3'});
    expect(c.values.keys, ['Input_1']);
    expect(c.isFieldVisible(c.schema.pluginByKey('Input_3')!), isFalse);
    expect(c.buildFormFields()['Input_3'], '');
    c.resetToPrefill();
    expect(c.isFieldVisible(c.schema.pluginByKey('Input_3')!), isTrue);
    expect(c.values['Input_3'], '乙');
    expect(() => c.values['Input_1'] = '绕过规则', throwsUnsupportedError);
  });

  test('多选、地区、日期和国家在填值和回填之间使用相同的类型，选项更新保留有效选择', () {
    final c = _controller({
      'SelectV2_1': _plugin('dSelectV2', {'isMultiple': true}),
      'Region_2': _plugin('dRegion'),
      'Calendar_3': _plugin('dCalendar', {'datetype': 'date'}),
      'CountryV2_4': _plugin('dCountryV2'),
      'DataSource_5': _plugin('dDataSource', {
        'sourceid': 5,
        'resultKey': 'setplugin',
        'mapConfig': {
          'SelectV2_1': {'key': 'choices'},
          'Region_2': {'key': 'region'},
          'Calendar_3': {'key': 'date'},
          'CountryV2_4': {'key': 'country'},
        },
      }),
      'DataSource_6': _plugin('dDataSource', {
        'sourceid': 6,
        'resultKey': 'SelectV2_1',
        'targetColumn': 2,
      }),
    });
    c.applyDataSourceValue(c.schema.pluginByKey('DataSource_5')!, {
      'choices': [
        {'value': 1},
        {'value': 2},
      ],
      'region': {'details': '地址'},
      'date': '2026-02-28T16:00:00.000Z',
      'country': [
        {'id': '036', 'name': '澳大利亚'},
      ],
    });
    final choices = c.values['SelectV2_1'] as Set<String>;
    expect(choices, {'1', '2'});
    expect(() => choices.add('3'), throwsUnsupportedError);
    expect((c.values['Region_2'] as ServiceRegionSelection).details, '地址');
    expect(c.values['Calendar_3'], DateTime(2026, 3));
    expect((c.values['CountryV2_4'] as ServiceCountry).id, '036');
    c.applyDataSourceValue(c.schema.pluginByKey('DataSource_6')!, [
      {'id': 2, 'label': '乙'},
    ]);
    expect(c.values['SelectV2_1'], {'2'});
    expect(c.buildFormFields()['SelectV2_1'], [
      {'value': '2', 'name': '乙'},
    ]);
  });

  testWithQuickJs('显隐规则清空单值取数的目标后，配对的数据源也不会残留在提交体', () {
    final c = _controller({
      'Input_1': _plugin('dInput'),
      'Input_2': _plugin('dInput'),
      'DataSource_3': _plugin('dDataSource', {
        'sourceid': 3,
        'resultKey': 'Input_2',
      }),
      'ShowHide_4': _plugin('dShowHide', {
        'conditions': [
          {'expression': "{p_Input_1}=='隐藏'"},
        ],
        'controls': [_action(0, 'Input_2', false)],
      }),
    });
    final source = c.schema.pluginByKey('DataSource_3')!;
    c.applyDataSourceValue(source, '示例');
    expect(c.buildFormFields()['DataSource_3'], {'list': '示例'});
    c.setValue('Input_1', '隐藏');
    c.applyDataSourceValue(source, '延迟回填');
    expect(
      c.buildFormFields().keys,
      unorderedEquals(['Input_1', 'ShowHide_4']),
    );
  });
}
