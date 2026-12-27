part of '../engine/service_form_controller.dart';

/// 校验问题类型。
enum ServiceValidationKind { required, dateRange, invalid, custom }

/// 一次校验发现的问题。
class ServiceValidationIssue {
  /// 相关字段 key（自定义校验可为空）。
  final String fieldKey;

  final ServiceValidationKind kind;

  /// 说明文案（Validate 插件的服务端 alert 原样带出；为空时 UI 用 l10n）。
  final String? message;

  const ServiceValidationIssue(this.fieldKey, this.kind, {this.message});

  @override
  String toString() => 'ServiceValidationIssue($fieldKey, $kind, $message)';
}

extension ServiceFormValidation on ServiceFormController {
  /// 提交前校验。返回 null 表示通过。
  ///
  /// 规则：每个**可见**的可编辑字段若当前必填则按类型判空；
  /// 然后检查服务端下发的 Validate 规则。
  ServiceValidationIssue? validate() {
    if (_failedRule case final key?) {
      return ServiceValidationIssue(key, ServiceValidationKind.invalid);
    }
    for (final p in _editable) {
      if (!isFieldVisible(p)) continue;
      final value = values[p.key];
      if (value is String &&
              p.maxLength > 0 &&
              value.runes.length > p.maxLength ||
          p.type == ServiceFieldType.file &&
              value is List &&
              value.length > p.maxCount) {
        return ServiceValidationIssue(p.key, ServiceValidationKind.invalid);
      }
      if (p.type == ServiceFieldType.calendar && value is DateTime) {
        final first = p.firstDate;
        final last = p.lastDate;
        final day = DateTime(value.year, value.month, value.day);
        if ((first != null && day.isBefore(first)) ||
            (last != null && day.isAfter(last))) {
          return ServiceValidationIssue(p.key, ServiceValidationKind.dateRange);
        }
      }
      if (isFieldRequired(p.key) && _isEmptyValue(p, value)) {
        return ServiceValidationIssue(p.key, ServiceValidationKind.required);
      }
    }
    for (final plugin in schema.plugins) {
      if (plugin.type != ServiceFieldType.validate ||
          !schema.canWrite(plugin.key)) {
        continue;
      }
      final raw = plugin.raw;
      final target = safeString(raw['validateKey']);
      final value = values[target]?.toString() ?? '';
      final field = schema.pluginByKey(target);
      if (field != null && !isFieldVisible(field)) continue;
      final predicate = plugin.validationPredicate;
      if (predicate != null) {
        final hit = _matches(plugin.key, predicate);
        if (_failedRule != null) {
          return ServiceValidationIssue(
            plugin.key,
            ServiceValidationKind.invalid,
          );
        }
        if (!hit) continue;
        if (plugin.dateOrderRule case final rule?) {
          return ServiceValidationIssue(
            rule.secondKey,
            ServiceValidationKind.custom,
            message: rule.message.isEmpty ? null : rule.message,
          );
        }
      } else if (safeInt(raw['type']) != 1 ||
          value.isEmpty ||
          serviceValidators[safeInt(raw['method'])]?.hasMatch(value) != false) {
        continue;
      }
      final message = safeString(raw['alert']);
      return ServiceValidationIssue(
        target,
        ServiceValidationKind.invalid,
        message: message.isEmpty ? null : message,
      );
    }
    return null;
  }

  bool _isEmptyValue(ServiceFormPlugin p, Object? v) {
    return switch (p.type) {
      ServiceFieldType.radio ||
      ServiceFieldType.select ||
      ServiceFieldType.selectV2 =>
        v is Set ? v.isEmpty : v == null || v.toString().isEmpty,
      ServiceFieldType.checkbox => v is! Set || v.isEmpty,
      ServiceFieldType.user ||
      ServiceFieldType.input ||
      ServiceFieldType.multiInput ||
      ServiceFieldType.dataSource => v == null || v.toString().trim().isEmpty,
      ServiceFieldType.countryV2 => v is! ServiceCountry || !p.allowsCountry(v),
      ServiceFieldType.region =>
        v is! ServiceRegionSelection ||
            v.isEmpty ||
            (p.verifyFullRegion && !v.isComplete(p.regionDepth)),
      ServiceFieldType.file => v is! List || v.isEmpty,
      ServiceFieldType.calendar => v == null,
      _ => v == null,
    };
  }

  bool _hasValue(ServiceFormPlugin p, Object? v) => !_isEmptyValue(p, v);
}
