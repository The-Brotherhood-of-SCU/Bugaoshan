import 'dart:async';

import 'service_form_controller.dart';
import '../models/service_plugin_models.dart';

typedef ServiceSourceLoader = Future<Map<String, dynamic>?> Function(
  ServiceDataSourceRef ref,
  Map<String, Object?> arguments,
);

/// 单张表单的取数生命周期。请求只读已就绪的输入，互不依赖的请求可以并行。
class ServiceFormScheduler {
  ServiceFormScheduler(
    this.form, {
    required this.load,
    required this.onChanged,
    required this.onError,
  });

  final ServiceFormController form;
  final ServiceSourceLoader load;
  final void Function() onChanged;
  final void Function(Object error, StackTrace stack) onError;
  final _waiting = <ServiceFormPlugin>{};
  final _running = <ServiceFormPlugin, Object>{};
  final _failed = <ServiceFormPlugin>{};
  final _blocked = <ServiceFormPlugin>{};
  bool _disposed = false;

  bool get pending => _waiting.isNotEmpty || _running.isNotEmpty;
  bool get failed => _failed.isNotEmpty;

  void prefill() {
    if (_disposed) return;
    _running.clear();
    _failed.clear();
    _blocked.clear();
    _waiting.addAll(form.schema.sourceGraph.ordered);
    _dispatch();
  }

  void change(String key, Object? value) {
    if (_disposed) return;
    _invalidate(form.setValue(key, value));
    _dispatch();
  }

  void _invalidate(Set<String> keys) {
    for (final source in form.invalidateInputs(keys)) {
      _running.remove(source);
      _failed.remove(source);
      _blocked.remove(source);
      _waiting.add(source);
    }
  }

  void retry() {
    if (_disposed || !failed) return;
    _waiting
      ..addAll(_failed)
      ..addAll(_blocked);
    _failed.clear();
    _blocked.clear();
    _dispatch();
  }

  void _dispatch() {
    if (!form.canEdit) {
      dispose();
      onChanged();
      return;
    }
    final graph = form.schema.sourceGraph;
    for (final source in graph.ordered) {
      if (!_waiting.contains(source)) continue;
      final parents = graph.parentsOf(source);
      if (parents.any((p) => _waiting.contains(p) || _running.containsKey(p))) {
        continue;
      }
      _waiting.remove(source);
      if (parents.any((p) => _failed.contains(p) || _blocked.contains(p))) {
        _blocked.add(source);
        continue;
      }
      final arguments = form.sourceArguments(source);
      if (arguments == null) continue;
      final request = _running[source] = Object();
      unawaited(_fetch(source, arguments, request));
    }
    onChanged();
  }

  Future<void> _fetch(
    ServiceFormPlugin source,
    Map<String, Object?> arguments,
    Object request,
  ) async {
    // 每次编辑先撤销整条下游链。过期回包不能改值，也不能结束后发请求的加载态。
    try {
      final response = await load(source.dataSource!, arguments);
      if (_running[source] != request) return;
      if (response == null) {
        _failed.add(source);
      } else {
        _invalidate(form.applyDataSourceValue(source, response['list']));
      }
    } catch (error, stack) {
      onError(error, stack);
      if (_running[source] != request) return;
      _failed.add(source);
    }
    // 回填可能触发隐藏并清空本次请求自己的输入，此时也要继续派发等待项。
    _running.remove(source);
    _dispatch();
  }

  void dispose() {
    _disposed = true;
    _waiting.clear();
    _running.clear();
  }
}
