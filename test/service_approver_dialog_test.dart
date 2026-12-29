import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_approver_dialog.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ServiceApproverNode _node({
  List<ServiceApproverUser>? users,
  bool selectable = true,
  bool limitNumber = false,
  int minNumber = 1,
  int maxNumber = 0,
  int smsPermit = 0,
}) {
  return ServiceApproverNode(
    nodeKey: 'Activity_1',
    nodeName: '辅导员审核',
    selectable: selectable,
    users:
        users ??
        const [
          ServiceApproverUser(uid: 'u1', name: '张老师'),
          ServiceApproverUser(uid: 'u2', name: '李老师'),
        ],
    limitNumber: limitNumber,
    minNumber: minNumber,
    maxNumber: maxNumber,
    smsPermit: smsPermit,
  );
}

class _DialogResult {
  List<ServiceApproverSelection>? value;
}

Future<_DialogResult> _showDialog(
  WidgetTester tester,
  List<ServiceApproverNode> nodes,
) async {
  final result = _DialogResult();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              result.value = await showServiceApproverDialog(context, nodes);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  test('autoSelectServiceApprovers 在候选人数不足 minNumber 时返回 null', () {
    final node = _node(
      users: const [ServiceApproverUser(uid: 'u1', name: '张老师')],
      selectable: false,
      minNumber: 2,
    );

    expect(autoSelectServiceApprovers([node]), isNull);
  });

  testWidgets('审批人少于 minNumber 时阻止提交并提示', (tester) async {
    final node = _node(limitNumber: true, minNumber: 2, maxNumber: 2);
    final result = await _showDialog(tester, [node]);

    expect(find.text('选择审批人'), findsOneWidget);
    await tester.tap(find.text('确定提交'));
    await tester.pump();
    expect(find.text('请先选择「辅导员审核」的审批人'), findsOneWidget);

    await tester.tap(find.text('张老师'));
    await tester.pump();
    await tester.tap(find.text('确定提交'));
    await tester.pump();
    expect(find.text('「辅导员审核」至少需要选择 2 名审批人'), findsOneWidget);

    await tester.tap(find.text('李老师'));
    await tester.pump();
    await tester.tap(find.text('确定提交'));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.single.uids, ['u1', 'u2']);
  });

  testWidgets('limitNumber 保留最近选择，smsPermit == 2 显示短信选项', (tester) async {
    final node = _node(
      users: const [
        ServiceApproverUser(uid: 'u1', name: '张老师'),
        ServiceApproverUser(uid: 'u2', name: '李老师'),
        ServiceApproverUser(uid: 'u3', name: '王老师'),
      ],
      limitNumber: true,
      minNumber: 1,
      maxNumber: 2,
      smsPermit: 2,
    );
    final result = await _showDialog(tester, [node]);

    expect(find.text('全选'), findsNothing);
    await tester.tap(find.text('张老师'));
    await tester.pump();
    await tester.tap(find.text('李老师'));
    await tester.pump();
    await tester.tap(find.text('王老师'));
    await tester.pump();
    await tester.tap(find.text('给办理人员发送短信'));
    await tester.pump();
    await tester.tap(find.text('确定提交'));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.single.uids, ['u2', 'u3']);
    expect(result.value!.single.smsSend, 1);
  });
}
