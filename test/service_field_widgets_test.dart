import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_field_widgets.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:bugaoshan/widgets/common/service_region_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
  });
  tearDown(() async => getIt.reset());

  for (final type in [ServiceFieldType.input, ServiceFieldType.multiInput]) {
    testWidgets('$type 同步回填和清空，普通重建保留光标与输入法组合区', (tester) async {
      final edits = <String>[];
      Future<void> render(String value) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ServiceInputField(
              plugin: ServiceFormPlugin(key: 'field', type: type),
              isRequired: false,
              initialValue: value,
              onChanged: edits.add,
            ),
          ),
        ),
      );

      await render('旧');
      final controller = tester
          .widget<TextField>(find.byType(TextField))
          .controller!;
      await render('新值');
      expect(controller.text, '新值');
      const input = TextEditingValue(
        text: '拼音',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 2),
      );
      await tester.showKeyboard(find.byType(TextField));
      tester.testTextInput.updateEditingValue(input);
      await render(input.text);
      expect(controller.value, input);
      await render('');
      expect(controller.text, isEmpty);
      expect(edits, ['拼音']);
    });
  }

  testWidgets('地区选择和详细地址跟随回填及清空，不把回填当成用户编辑', (tester) async {
    final edits = <ServiceRegionSelection>[];
    Future<void> render(ServiceRegionSelection? value) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceRegionPicker(
            provinces: const [],
            initial: value,
            onChanged: edits.add,
          ),
        ),
      ),
    );
    await render(null);
    await render(
      const ServiceRegionSelection(
        province: ServiceRegionNode(label: '四川省', value: '510000'),
        details: '示例地址',
      ),
    );
    expect(find.text('四川省'), findsOneWidget);
    expect(find.text('示例地址'), findsOneWidget);
    await render(null);
    expect(find.text('四川省'), findsNothing);
    expect(find.text('示例地址'), findsNothing);
    expect(edits, isEmpty);
    await tester.enterText(find.byType(TextField), '新地址');
    expect(edits.single.details, '新地址');
  });
}
