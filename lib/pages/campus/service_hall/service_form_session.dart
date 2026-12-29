import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/engine/service_form_controller.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/engine/service_form_scheduler.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_plugin_models.dart';
import 'package:bugaoshan/scu_backend/service_hall/form/models/service_region.dart';
import 'package:bugaoshan/utils/app_log.dart';

sealed class ServiceSubmission {}

enum ServiceSubmissionStatus implements ServiceSubmission {
  ignored,
  success,
  loginRequired,
  failed,
}

class ServiceInvalidField extends ServiceSubmission {
  final ServiceValidationIssue issue;
  final String label;
  ServiceInvalidField(this.issue, this.label);
}

class ServiceSubmitFailed extends ServiceSubmission {
  final String message;
  ServiceSubmitFailed(this.message);
}

class ServiceApproverRequired extends ServiceSubmission {
  final List<ServiceApproverNode> nodes;
  final Map<String, Map<String, dynamic>> formData;
  final String? serverMessage;
  ServiceApproverRequired(
    this.nodes, {
    required this.formData,
    this.serverMessage,
  });
}

/// 一个已打开的事项对应一个会话。多张表单共享部门和提交事务，字段与取数各自独立。
class ServiceFormSession extends ChangeNotifier {
  static const _tag = 'ServiceFormSession';

  ServiceFormSession({
    required this.api,
    required this.forms,
    required this.starterDepartId,
  }) {
    for (final form in forms) {
      _schedulers[form] = ServiceFormScheduler(
        form,
        load: (ref, arguments) => api.fetchDataSourceValue(
          appId: form.schema.appId,
          ref: ref,
          arguments: arguments,
          starterDepartId: starterDepartId,
        ),
        onChanged: _sourcesChanged,
        onError: (error, stack) =>
            AppLog.e(_tag, '表单数据源加载失败', error: error, stackTrace: stack),
      );
    }
  }

  final ServiceApiService api;
  final List<ServiceFormController> forms;
  final String starterDepartId;
  final _schedulers = <ServiceFormController, ServiceFormScheduler>{};

  List<ServiceRegionNode> _regions = const [];
  List<ServiceRegionNode> get regions => _regions;
  bool _disposed = false;
  bool _submitting = false;
  bool get submitting => _submitting;
  bool _prefilling = false;
  bool get prefilling => _prefilling;
  bool get pending => _schedulers.values.any((s) => s.pending);
  bool get failed => _schedulers.values.any((s) => s.failed);
  bool get _editable =>
      !_disposed && forms.isNotEmpty && forms.every((form) => form.canEdit);
  bool get canSubmit => _editable && !submitting && !pending && !prefilling;
  int _revision = 0;
  int get revision => _revision;

  void prefill() {
    if (!_editable) return;
    for (final scheduler in _schedulers.values) {
      scheduler.prefill();
    }
    _prefilling = pending;
  }

  void _sourcesChanged() {
    if (!pending) _prefilling = false;
    notifyListeners();
  }

  void change(ServiceFormController form, String key, Object? value) {
    if (_editable && !submitting) _schedulers[form]!.change(key, value);
  }

  void retrySources() {
    if (!_editable || submitting) return;
    for (final scheduler in _schedulers.values) {
      scheduler.retry();
    }
  }

  Future<void> loadRegions() async {
    if (!forms
        .expand((c) => c.schema.editablePlugins)
        .any((p) => p.type == ServiceFieldType.region)) {
      return;
    }
    try {
      List<dynamic> data;
      try {
        data = await api.fetchProvinces();
        if (data.isEmpty) throw StateError('empty provinces');
      } catch (error) {
        if (_disposed) return;
        AppLog.w(_tag, '在线地区数据不可用，使用本地数据', error: error);
        data = jsonDecode(
          await rootBundle.loadString('assets/region_data.json'),
        ) as List;
      }
      if (_disposed) return;
      _regions = data
          .whereType<Map<String, dynamic>>()
          .map(ServiceRegionNode.fromJson)
          .toList(growable: false);
      notifyListeners();
    } catch (error, stack) {
      AppLog.e(_tag, '地区数据加载失败', error: error, stackTrace: stack);
    }
  }

  Future<ServiceSubmission> submit({
    List<ServiceApproverSelection>? specialApprovers,
    Map<String, Map<String, dynamic>>? preparedFormData,
  }) async {
    if (!canSubmit) return ServiceSubmissionStatus.ignored;
    var formData = preparedFormData;
    if (formData == null) {
      for (final form in forms) {
        final issue = form.validate();
        if (!form.canEdit) return ServiceSubmissionStatus.ignored;
        if (issue != null) {
          return ServiceInvalidField(issue, form.labelOfKey(issue.fieldKey));
        }
      }
    }
    _submitting = true;
    notifyListeners();
    try {
      final appId = forms.first.schema.appId;
      if (formData == null) {
        formData = <String, Map<String, dynamic>>{};
        for (final form in forms) {
          // 临时上传结果与本地选择隔离，上传失败后仍能继续编辑。
          final uploads = <String, List<ServiceAttachment>>{};
          for (final p in form.schema.editablePlugins) {
            if (p.type != ServiceFieldType.file || !form.isFieldVisible(p)) {
              continue;
            }
            final files = form.values[p.key];
            if (files is! List) continue;
            for (final file in files.whereType<File>()) {
              final attachment = await api.uploadAttachment(
                file,
                appId: appId,
                imageOnly: p.isImageUpload,
              );
              if (_disposed) return ServiceSubmissionStatus.ignored;
              (uploads[p.key] ??= []).add(attachment);
            }
          }
          formData[form.schema.formId] = form.buildFormFields(uploads: uploads);
        }
      }
      AppLog.i(_tag, 'submit appId=$appId formCount=${formData.length}');
      await api.submitMatter(
        appId,
        formData,
        starterDepartId: starterDepartId,
        specialApprovers: specialApprovers,
      );
      if (_disposed) return ServiceSubmissionStatus.ignored;
      for (final form in forms) {
        form.resetToPrefill();
      }
      _revision++;
      prefill();
      return ServiceSubmissionStatus.success;
    } catch (error, stack) {
      AppLog.e(_tag, '事项提交失败', error: error, stackTrace: stack);
      if (error is UnauthenticatedException) {
        return ServiceSubmissionStatus.loginRequired;
      }
      if (error is ServiceApproverRequiredException && formData != null) {
        return ServiceApproverRequired(
          error.nodes,
          formData: formData,
          serverMessage: error.serverMessage,
        );
      }
      if (error is ServiceSubmitException && error.serverMessage != null) {
        return ServiceSubmitFailed(error.serverMessage!);
      }
      return ServiceSubmissionStatus.failed;
    } finally {
      _submitting = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final scheduler in _schedulers.values) {
      scheduler.dispose();
    }
    super.dispose();
  }
}
