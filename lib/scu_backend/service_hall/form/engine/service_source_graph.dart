part of '../models/service_plugin_models.dart';

/// 按取数依赖排序，和页面控件的 sort 无关。每一张表单独立建图。
class ServiceSourceGraph {
  final _parents = <ServiceFormPlugin, Set<ServiceFormPlugin>>{};
  final _inputs = <ServiceFormPlugin, Map<String, String>>{};
  late final List<ServiceFormPlugin> ordered;
  late final List<String> blockedKeys;

  ServiceSourceGraph(List<ServiceFormPlugin> sources) {
    final writers = <String, List<ServiceFormPlugin>>{};
    for (final source in sources) {
      for (final key in [source.key, ...source.targetFields]) {
        (writers[key] ??= []).add(source);
      }
    }
    for (final source in sources) {
      final inputs = _inputs[source] = Map.unmodifiable(source.inputFields);
      _parents[source] = {for (final key in inputs.values) ...?writers[key]};
    }

    final sorted = <ServiceFormPlugin>{};
    final remaining = sources.toSet();
    while (remaining.isNotEmpty) {
      final ready = remaining
          .where((s) => _parents[s]!.every(sorted.contains))
          .toList();
      if (ready.isEmpty) break;
      sorted.addAll(ready);
      remaining.removeAll(ready);
    }
    ordered = List.unmodifiable(sorted);
    // 循环依赖及其下游无法安全预填，保留字段供只读预览。
    blockedKeys = List.unmodifiable(remaining.map((s) => s.key));
  }

  Map<String, String> inputsOf(ServiceFormPlugin source) => _inputs[source]!;
  Iterable<ServiceFormPlugin> parentsOf(ServiceFormPlugin source) =>
      _parents[source]!;
}
