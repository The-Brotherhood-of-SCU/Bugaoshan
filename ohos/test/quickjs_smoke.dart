import 'package:bugaoshan/ohos_bootstrap/ohos_platform_adapter.dart';
import 'package:bugaoshan/platform/platform_adapter.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/engine/service_form_controller.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:flutter/widgets.dart';

/// 单独打包运行，验证 HAP 内的动态库加载和表单联动，不触发校园登录。
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformAdapter.instance = OhosPlatformAdapter();
  final status = _checkRules() ? 'PASS' : 'FAIL';
  debugPrint('Bugaoshan QuickJS smoke: $status');
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: Text('QuickJS $status')),
    ),
  );
}

bool _checkRules() {
  const fields = {
    'Input_1': {},
    'Input_2': {},
    'ShowHide_3': {
      'conditions': [
        {'expression': 'Number({p_Input_1}) * 2 > 10'},
      ],
      'controls': [
        {
          'conkey': 0,
          'setInfo': {
            'plugins': ['Input_2'],
            'isRequired': 1,
          },
        },
      ],
    },
    'Validate_4': {
      'type': 2,
      'rule': '{p_Input_2}.length > 3',
      'alert': 'too long',
    },
  };
  final schema = ServiceFormSchema(
    appId: 'smoke',
    formId: '1',
    plugins: [
      for (final item in fields.entries)
        ServiceFormPlugin.fromJson({
          'key': item.key,
          'attr': {'data': item.value},
        }, formId: '1'),
    ],
    auth: {for (final key in fields.keys) key: 'writable'},
    data: {},
  );
  for (var i = 0; i < 2; i++) {
    final form = ServiceFormController(
      schema,
      onRuleError: (error, stack) {
        debugPrint('QuickJS smoke error $error\n$stack');
      },
    );
    try {
      if (!form.canEdit || form.validate() != null) return false;
      form.setValue('Input_1', '6');
      if (form.validate()?.kind != ServiceValidationKind.required) return false;
      form.setValue('Input_2', '1234');
      if (form.validate()?.message != 'too long') return false;
      form.setValue('Input_2', '已填写');
      if (form.validate() != null) return false;
    } finally {
      form.dispose();
    }
  }
  return true;
}
