import 'package:flutter/material.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';

/// 当每个节点都无需用户选择（不可选或仅 1 名候选人）且均有候选人时，
/// 直接返回默认选中结果，跳过弹窗；否则返回 null 交由弹窗处理。
List<ServiceApproverSelection>? autoSelectServiceApprovers(
  List<ServiceApproverNode> nodes,
) {
  if (nodes.isEmpty) return null;
  for (final node in nodes) {
    if (node.users.isEmpty) return null;
    if (node.users.length < (node.minNumber > 1 ? node.minNumber : 1)) {
      return null;
    }
    if (node.selectable && node.users.length > 1) return null;
  }
  return [
    for (final node in nodes)
      ServiceApproverSelection(
        nodeKey: node.nodeKey,
        subprocessIndex: node.subprocessIndex,
        uids: [for (final u in node.users) u.uid],
      ),
  ];
}

/// 办事大厅提交返回 `e=10100` 时弹出的审批人选择对话框。
///
/// 规则与学校网页端 `nextNode` 组件一致：
/// - `selectable == false` 时只读全选；
/// - `selectable == true` 且仅 1 名候选人时默认勾选；超过 1 人时默认不选；
/// - `limitNumber == true` 时按 `maxNumber` 保留最近选中的审批人；
/// - `smsPermit == 2` 时提供「给办理人员发送短信」选项，默认关闭；
/// - 提交前校验每个节点至少选择 1 名审批人。
Future<List<ServiceApproverSelection>?> showServiceApproverDialog(
  BuildContext context,
  List<ServiceApproverNode> nodes,
) {
  return showDialog<List<ServiceApproverSelection>>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ServiceApproverDialog(nodes: nodes),
  );
}

class _ServiceApproverDialog extends StatefulWidget {
  final List<ServiceApproverNode> nodes;

  const _ServiceApproverDialog({required this.nodes});

  @override
  State<_ServiceApproverDialog> createState() => _ServiceApproverDialogState();
}

class _ServiceApproverDialogState extends State<_ServiceApproverDialog> {
  int _index = 0;
  final _selected = <String, List<String>>{};
  final _smsSend = <String, bool>{};
  String? _errorText;

  @override
  void initState() {
    super.initState();
    for (final node in widget.nodes) {
      final key = node.compositeKey;
      if (!node.selectable || node.users.length == 1) {
        _selected[key] = [for (final u in node.users) u.uid];
      } else {
        _selected[key] = <String>[];
      }
      if (node.smsPermit == 2) {
        _smsSend[key] = false;
      }
    }
  }

  ServiceApproverNode get _current => widget.nodes[_index];

  void _toggleUser(ServiceApproverNode node, String uid, bool checked) {
    final key = node.compositeKey;
    final list = _selected[key]!;
    setState(() {
      _errorText = null;
      if (checked) {
        if (!list.contains(uid)) list.add(uid);
        if (node.limitNumber &&
            node.maxNumber > 0 &&
            list.length > node.maxNumber) {
          list.removeRange(0, list.length - node.maxNumber);
        }
      } else {
        list.remove(uid);
      }
    });
  }

  void _toggleAll(ServiceApproverNode node, bool checked) {
    final key = node.compositeKey;
    setState(() {
      _errorText = null;
      _selected[key] = checked
          ? [for (final u in node.users) u.uid]
          : <String>[];
    });
  }

  void _confirm() {
    final l10n = AppLocalizations.of(context)!;
    for (var i = 0; i < widget.nodes.length; i++) {
      final node = widget.nodes[i];
      final uids = _selected[node.compositeKey] ?? const [];
      final name = node.nodeName.isEmpty
          ? l10n.serviceApproverNodeFallback(i + 1)
          : node.nodeName;
      final minCount = node.minNumber > 1 ? node.minNumber : 1;
      if (uids.isEmpty) {
        setState(() {
          _index = i;
          _errorText = l10n.serviceApproverRequired(name);
        });
        return;
      }
      if (uids.length < minCount) {
        setState(() {
          _index = i;
          _errorText = l10n.serviceApproverMinSelection(name, minCount);
        });
        return;
      }
    }
    final result = [
      for (final node in widget.nodes)
        ServiceApproverSelection(
          nodeKey: node.nodeKey,
          subprocessIndex: node.subprocessIndex,
          uids: List<String>.from(_selected[node.compositeKey]!),
          smsSend: (_smsSend[node.compositeKey] ?? false) ? 1 : 0,
        ),
    ];
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final node = _current;
    final key = node.compositeKey;
    final selectedUids = _selected[key] ?? const [];
    final allSelected =
        node.users.isNotEmpty && selectedUids.length == node.users.length;
    final canSelectAll = node.selectable && !node.limitNumber;

    return AlertDialog(
      title: Text(l10n.serviceApproverDialogTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.nodes.length > 1) ...[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < widget.nodes.length; i++)
                    ChoiceChip(
                      label: Text(
                        widget.nodes[i].nodeName.isEmpty
                            ? l10n.serviceApproverNodeFallback(i + 1)
                            : widget.nodes[i].nodeName,
                      ),
                      selected: i == _index,
                      onSelected: (_) => setState(() {
                        _index = i;
                        _errorText = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ] else if (node.nodeName.isNotEmpty) ...[
              Text(
                node.nodeName,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
            ],
            if (canSelectAll && node.users.length > 1)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.selectAll),
                value: allSelected,
                onChanged: (v) => _toggleAll(node, v ?? false),
              ),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: node.users.length,
                  itemBuilder: (context, i) {
                    final user = node.users[i];
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(user.name.isEmpty ? user.uid : user.name),
                      subtitle: user.departName.isEmpty
                          ? null
                          : Text(user.departName),
                      value: selectedUids.contains(user.uid),
                      onChanged: node.selectable
                          ? (v) => _toggleUser(node, user.uid, v ?? false)
                          : null,
                    );
                  },
                ),
              ),
            ),
            if (node.smsPermit == 2) ...[
              const Divider(height: 12),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.serviceApproverSms),
                value: _smsSend[key] ?? false,
                onChanged: (v) => setState(() => _smsSend[key] = v ?? false),
              ),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.serviceApproverBackToEdit),
        ),
        FilledButton(
          onPressed: _confirm,
          child: Text(l10n.serviceApproverConfirmSubmit),
        ),
      ],
    );
  }
}
