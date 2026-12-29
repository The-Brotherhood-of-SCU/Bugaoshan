import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/scu_backend/core/api_request.dart';
import 'package:bugaoshan/scu_backend/core/cookie_client.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_auth.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/app_logger.dart';
import 'package:bugaoshan/utils/constants.dart';
import 'package:bugaoshan/utils/json_utils.dart';

import 'form/models/service_form_fields.dart' show ServiceAttachment;
import 'form/models/service_form_models.dart';
import 'form/models/service_plugin_models.dart';

export 'form/models/service_form_fields.dart' show ServiceAttachment;

part 'service_api_models.dart';
part 'service_form_loader.dart';

/// 事项可能在目录加载后关闭。此时不能再用旧的表单元数据兜底。
class ServiceMatterDisabledException extends ServiceException {
  const ServiceMatterDisabledException() : super('应用未启用');
}

/// 事项提交被服务端拒绝。仅在内存中保留 [serverMessage] 供界面提示，
/// 不写入 [message] 以避免业务错误回显用户输入被持久化到日志。
class ServiceSubmitException extends ServiceException {
  final String? serverMessage;
  const ServiceSubmitException(super.message, {this.serverMessage});
}

/// 事项提交返回 `e=10100`，要求先在界面为下一节点指定审批人。
class ServiceApproverRequiredException extends ServiceSubmitException {
  final List<ServiceApproverNode> nodes;
  const ServiceApproverRequiredException(
    super.message, {
    required this.nodes,
    super.serverMessage,
  });
}

/// 网上办事大厅 API Service（第1层）
///
/// service.scu.edu.cn 的动态表单事项 API。认证通过 [ServiceAuth]
/// （CAS 会话 cookie `vjuid`），请求由 [CookieClient] 自动携带。
///
/// # 真实接口（app_id=350 已通过抓包确认，其余事项同一引擎）
///
/// 从学校服务目录获取事项，由同一套动态表单引擎处理：
/// - 目录：`GET /api/apps/service-list`
/// - 流程信息（含表单编号）：`GET /site/process/start-info?app_id=X`
/// - 表单 schema（权限+预填）：`GET /site/form/start-data?app_id=X`
/// - 表单插件：`GET /site/form/get-formv?bpmn_id=X&id=Y`
/// - 数据源取数（如辅导员）：`POST /site/data-source/detail`
/// - 省市区字典：`GET /api/dictionary/province`
/// - 附件上传：`POST /site/attach/auth-upload`
/// - **提交申请**：`POST /site/apps/launch`
/// - 我的申请：  `GET /site/process/inst-list`
///
/// 提交体结构（来自真实抓包）：
/// `data={"app_id":"350","node_id":"","form_data":{"1419":{...}},"userview":1}&step=0&agent_uid=&starter_depart_id=395876`
class ServiceApiService {
  static const String _tag = 'ServiceApiService';

  final ServiceAuth _auth;
  final AppLogger _log;
  ServiceApiService(this._auth) : _log = getIt<AppLogger>();

  static const String _base = 'https://service.scu.edu.cn';

  /// 未指定发起部门时交由学校按当前登录人选择。
  static const String kDefaultStarterDepartId = '';

  /// 接口路径（350 已通过抓包确认；get-formv 来自前端代码分析）。
  static const Map<String, String> paths = {
    'serviceList': '/api/apps/service-list',
    'formStartData': '/site/form/start-data',
    'processStartInfo': '/site/process/start-info',
    'processVariables': '/site/process/variables',
    'selectDepartment': '/site/user/select-department',
    'dataSourceDetail': '/site/data-source/detail',
    'attachUpload': '/site/attach/auth-upload',
    'countrySearch': '/api/country/search',
    'provinceDict': '/api/dictionary/province',
    'formPlugins': '/site/form/get-formv',
    'launch': '/site/apps/launch',
    'instList': '/site/process/inst-list',
  };

  Future<T> _request<T>(Future<T> Function(CookieClient client) fn) {
    return retryOnUnauthenticated(
      _auth.getClient,
      fn,
      invalidate: _auth.invalidate,
      logTag: 'ServiceApiService',
    );
  }

  Map<String, String> get _headers => {
    'Accept': 'application/json, text/plain, */*',
    'Content-Type': 'application/x-www-form-urlencoded',
    'Origin': _base,
    'Referer': _base,
    'User-Agent': kDefaultUserAgent,
    'X-Requested-With': 'XMLHttpRequest',
  };

  Map<String, String> get _jsonHeaders => {
    'Accept': 'application/json, text/plain, */*',
    'Content-Type': 'application/json;charset=UTF-8',
    'Origin': _base,
    'Referer': _base,
    'User-Agent': kDefaultUserAgent,
    'X-Requested-With': 'XMLHttpRequest',
  };

  void _checkSessionExpiry(String body, int statusCode) {
    if (statusCode == 302 ||
        statusCode == 401 ||
        statusCode == 403 ||
        body.trim().isEmpty) {
      final title = responseTitleForLog(body);
      if (title != null) {
        _log.w(
          _tag,
          '会话响应 HTTP $statusCode title=$title',
          category: LogCategory.business,
        );
      }
      throw const UnauthenticatedException();
    }
  }

  Map<String, dynamic> _decodeResponse(String body, int statusCode) {
    _checkSessionExpiry(body, statusCode);
    // 诊断日志仅记录长度与脱敏后的 HTML 标题，保留拒绝原因而不暴露正文。
    final title = responseTitleForLog(body);
    if (statusCode < 200 || statusCode >= 300) {
      AppLog.e(
        _tag,
        'non-2xx: status=$statusCode bodyLength=${body.length}'
        '${title == null ? '' : ' title=$title'}',
      );
    } else if (title != null) {
      AppLog.e(
        _tag,
        '响应非 JSON: status=$statusCode bodyLength=${body.length} title=$title',
      );
    }
    final json = jsonDecode(body) as Map<String, dynamic>;
    // e:10042 表示未登录（vjuid cookie 缺失/失效），交给认证层重试
    if (json['e']?.toString() == '10042') {
      throw const UnauthenticatedException('办事大厅会话已失效');
    }
    if (json['e']?.toString() == '1' && json['m'] == '应用未启用') {
      throw const ServiceMatterDisabledException();
    }
    // 业务错误可能回显输入内容，仅记录错误码。
    if (json['e']?.toString() != '0') {
      final msg = '业务错误 e=${json['e']} status=$statusCode';
      _log.e(_tag, msg, category: LogCategory.business);
    }
    return json;
  }

  /// 与网页「服务角色」筛选一致。identity 仅筛选目录，不代表账号有申请权限。
  Future<List<ServiceAppInfo>> fetchFormCatalog({
    StudentType studentType = StudentType.undergraduate,
  }) async {
    // 学校 /api/apps/get-departs 的 identity 列表将硕士和博士分开。
    final identities = switch (studentType) {
      StudentType.undergraduate => const ['42'],
      StudentType.graduate => const ['431', '432'],
    };
    final catalogs = await Future.wait(identities.map(_fetchRoleCatalog));
    final forms = <String, ServiceAppInfo>{};
    for (final catalog in catalogs) {
      for (final form in catalog) {
        if (forms[form.appId]?.available != true) forms[form.appId] = form;
      }
    }
    return forms.values.toList(growable: false);
  }

  Future<List<ServiceAppInfo>> _fetchRoleCatalog(String identity) async {
    final forms = <String, ServiceAppInfo>{};
    var received = 0;
    // 防止服务端分页异常时持续拉取。
    for (var page = 1; page <= 20; page++) {
      final json = await _request((client) async {
        final uri = Uri.parse('$_base${paths['serviceList']}').replace(
          queryParameters: {
            'p': '$page',
            'page_size': '100',
            'keyword': '',
            'identity': identity,
          },
        );
        final resp = await client.get(uri, headers: _jsonHeaders);
        return _decodeResponse(resp.body, resp.statusCode);
      });
      final data = json['d'];
      if (json['e']?.toString() != '0' ||
          data is! Map ||
          data['data'] is! List) {
        throw const ServiceException('获取办事大厅目录失败');
      }
      final rows = data['data'] as List;
      _addCatalogForms(forms, rows);
      received += rows.length;
      if (rows.isEmpty || received >= safeInt(data['total'])) {
        return forms.values.toList(growable: false);
      }
    }
    throw const ServiceException('办事大厅目录分页异常');
  }

  /// 获取事项的表单定义（字段 key、权限、已填数据）。
  Future<ServiceFormDefinition> fetchFormSchema(
    String appId, {
    String starterDepartId = kDefaultStarterDepartId,
  }) async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['formStartData']}').replace(
        queryParameters: {
          'app_id': appId,
          'node_id': '',
          'userview': '1',
          'agent_uid': '',
          'starter_depart_id': starterDepartId,
        },
      );
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() == '0' && json['d'] != null) {
      return ServiceFormDefinition.fromJson(json['d'] as Map<String, dynamic>);
    }
    throw ServiceException(json['m'] ?? '获取表单定义失败');
  }

  /// 获取事项的流程信息（`start-info`）。
  ///
  /// 返回流程编号、节点和关联表单编号；字段定义通过 [fetchFormPlugins] 获取。
  Future<Map<String, dynamic>> fetchStartInfo(String appId) async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['processStartInfo']}')
          .replace(queryParameters: {'app_id': appId});
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() == '0' && json['d'] is Map<String, dynamic>) {
      return json['d'] as Map<String, dynamic>;
    }
    throw ServiceException(json['m'] ?? '获取流程信息失败');
  }

  /// 获取表单插件定义（`get-formv`——插件定义的**主来源**；
  /// start-info 的 form 列表只有 form_id/version_id，不含插件）。
  ///
  /// 前端发起页通过 `GET /site/form/get-formv?id=Y&bpmn_id=X&sess_id=0&report_id=0`
  /// 拉取（被动抓包确认），返回 `d.plugins`（JSON 字符串，
  /// 解码后为 `{nowNum, plugins: {<key>: <plugin>}, rtplugins}`）。
  /// 返回原始 `d` 字段。
  Future<Map<String, dynamic>> fetchFormPlugins({
    required String bpmnId,
    required String formId,
    String starterDepartId = kDefaultStarterDepartId,
  }) async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['formPlugins']}').replace(
        queryParameters: {
          'id': formId,
          'bpmn_id': bpmnId,
          'sess_id': '0',
          'report_id': '0',
          'agent_uid': '',
          'starter_depart_id': starterDepartId,
        },
      );
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() == '0' && json['d'] is Map<String, dynamic>) {
      return json['d'] as Map<String, dynamic>;
    }
    throw ServiceException(json['m'] ?? '获取表单插件失败');
  }

  /// 获取当前用户的发起人部门 id（`select-department`）。
  ///
  /// 真实响应（被动抓包确认）：
  /// `d.depart[]` 为候选列表，前端取 `select==1` 项的 **college** 字段
  /// 作为后续所有请求的 starter_depart_id（如 395876）。
  /// 解析不出时返回 null，由调用方回退 [kDefaultStarterDepartId]。
  Future<String?> fetchStarterDepartId(String appId) async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['selectDepartment']}')
          .replace(queryParameters: {'app_id': appId});
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() != '0' || json['d'] == null) return null;
    return _extractDepartId(json['d']);
  }

  /// 获取 DataSource 字段的原始结果（如辅导员）。
  ///
  /// 网页端发起页通过 `POST /site/data-source/detail` 拉取（被动抓包确认：
  /// urlencoded body，参数形态与本实现一致），响应 `d.list`——
  /// 单值数据源（如辅导员 id=8）为字符串；多列数据源（如 337 的
  /// id=11 年级和返校日期）为对象 `{grade: ..., back_date: ...}`，
  /// 由 [ServiceDataSourceRef.mapConfig] 分发。
  ///
  /// 返回原始 `d` 字段（Map）；失败返回 null（由调用方决定是否阻塞提交）。
  Future<Map<String, dynamic>?> fetchDataSourceValue({
    required String appId,
    required ServiceDataSourceRef ref,
    Map<String, Object?> arguments = const {},
    String starterDepartId = kDefaultStarterDepartId,
  }) async {
    final json = await _request((client) async {
      final params = <String, String>{
        'id': ref.id,
        'inst_id': '0',
        'app_id': appId,
        'form_version_id': ref.formVersionId,
        'component': ref.component,
        'params[formId]': ref.formId,
        'params[pluginKey]': ref.component,
        'agent_uid': '',
        'starter_depart_id': starterDepartId,
        // 插件 sourceConfig 里的附加参数（前端以 configure[key] 形式发送）
        for (final entry in ref.configure.entries)
          'configure[${entry.key}]': entry.value,
      };
      for (final entry in arguments.entries) {
        if (entry.key == 'formId' || entry.key == 'pluginKey') continue;
        _encodeParameter(params, 'params[${entry.key}]', entry.value);
      }
      final body = Uri(queryParameters: params).query;
      final resp = await client.post(
        Uri.parse('$_base${paths['dataSourceDetail']}'),
        headers: _headers,
        body: body,
      );
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() != '0' || json['d'] == null) {
      _log.e(
        _tag,
        'fetchDataSourceValue 失败 e=${json['e']}',
        category: LogCategory.business,
      );
      return null;
    }
    final d = json['d'];
    _log.i(
      _tag,
      'fetchDataSourceValue(${ref.component}) -> type=${d.runtimeType}',
      category: LogCategory.business,
    );
    if (d is Map<String, dynamic>) return d;
    if (d is Map) return Map<String, dynamic>.from(d);
    return null;
  }

  /// CountryV2 与学校网页使用同一份国家/地区字典，过滤规则由插件下发。
  Future<List<ServiceCountry>> fetchCountries() async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['countrySearch']}');
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    final data = json['d'];
    if (json['e']?.toString() != '0' || data is! List) {
      throw const ServiceException('获取国家和地区失败');
    }
    final countries = [for (final row in data) ?ServiceCountry.tryParse(row)];
    if (countries.isEmpty) throw const ServiceException('国家和地区列表为空');
    return countries;
  }

  /// 获取省市区字典（去往地址 Region_80）。
  ///
  /// 接口：`GET /api/dictionary/province?agent_uid=&starter_depart_id=395876`
  /// 返回 `d` 字段的原始列表（可能为树形或扁平，由调用方按真实结构解析）。
  Future<List<dynamic>> fetchProvinces() async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['provinceDict']}').replace(
        queryParameters: {
          'agent_uid': '',
          'starter_depart_id': kDefaultStarterDepartId,
        },
      );
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() != '0' || json['d'] == null) {
      _log.e(
        _tag,
        'fetchProvinces 失败 e=${json['e']}',
        category: LogCategory.business,
      );
      return const [];
    }
    final d = json['d'];
    if (d is List) return d;
    if (d is Map && d['list'] is List) return d['list'] as List;
    if (d is Map && d['children'] is List) return d['children'] as List;
    _log.e(
      _tag,
      'fetchProvinces 未知结构: ${d.runtimeType}',
      category: LogCategory.business,
    );
    return const [];
  }

  /// 上传附件（File 字段，如 350 的 File_71 上传证明）。
  ///
  /// 接口：`POST /site/attach/auth-upload?category=all&inst_id=0`
  /// FormData 字段名 `upfile`。返回上传后的附件信息，用于组装 File 字段：
  /// `[{"name": 文件名, "url": "…/auth-download?file_id=<id>", "id": <id>}]`
  ///
  /// [imageOnly] 为 dXImage 使用单独的图片上传类别。
  /// [file] 本地图片文件。[fileName] 上传后的显示名（默认取文件 basename）。
  /// [appId] 仅用于 Referer 头（模拟对应事项的发起页）。
  Future<ServiceAttachment> uploadAttachment(
    File file, {
    String? fileName,
    required String appId,
    bool imageOnly = false,
  }) async {
    return _request((client) async {
      final uri = Uri.parse('$_base${paths['attachUpload']}').replace(
        queryParameters: imageOnly
            ? const {'category': 'image'}
            : const {'category': 'all', 'inst_id': '0'},
      );
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Accept': 'application/json, text/plain, */*',
          'Origin': _base,
          'Referer': '$_base/v2/matter/start?id=$appId',
          'User-Agent': kDefaultUserAgent,
          'X-Requested-With': 'XMLHttpRequest',
        })
        ..files.add(
          await http.MultipartFile.fromPath(
            'upfile',
            file.path,
            filename: fileName ?? file.uri.pathSegments.last,
          ),
        );

      final streamed = await client.sendOnce(request);
      final body = await streamed.stream.bytesToString();
      if (body.trim().isEmpty) throw const ServiceException('上传响应为空');
      _checkSessionExpiry(body, streamed.statusCode);
      // 上传接口响应是 `{url, size, title, original, state, type, id}` 结构，
      // **没有 `e` 字段**！不能用 _decodeResponse（会误判业务错误），也不能用
      // `json['e'] != 0` 判断（null 恒为 true）。这里直接用 url/state/id 判断。
      final Map<String, dynamic> json;
      try {
        // 上传接口可能返回"JSON 字符串"（body 形如 `"{\"url\":...}"`），
        // 需解一层。也可能是直接的对象。这里统一先 decode，再处理 String 包裹。
        var decoded = jsonDecode(body);
        if (decoded is String) {
          decoded = jsonDecode(decoded);
        }
        json = decoded as Map<String, dynamic>;
      } catch (e, logStackTrace) {
        AppLog.e(
          _tag,
          'uploadAttachment 失败',
          error: e,
          stackTrace: logStackTrace,
        );
        _log.e(
          _tag,
          'uploadAttachment 响应非 JSON: length=${body.length}',
          category: LogCategory.business,
        );
        throw ServiceException('上传失败');
      }
      final uploadOk =
          json['state'] == 'SUCCESS' || (!imageOnly && json['url'] != null);
      if (!uploadOk || json['id'] == null) {
        _log.e(
          _tag,
          'uploadAttachment 失败: state=${json['state']}',
          category: LogCategory.business,
        );
        throw ServiceException('上传失败');
      }
      final id = json['id']?.toString() ?? '';
      final original = (json['original'] ?? '').toString();
      final uploadPath = paths['attachUpload'] ?? '/site/attach/auth-upload';
      final downloadPath = uploadPath.replaceAll(
        'auth-upload',
        'auth-download',
      );
      final attachment = ServiceAttachment(
        name: original.isEmpty ? (fileName ?? 'attachment') : original,
        url: '$_base$downloadPath?file_id=$id',
        id: id,
      );
      _log.i(_tag, '附件上传完成', category: LogCategory.business);
      return attachment;
    });
  }

  /// 提交事项申请（`POST /site/apps/launch`）。
  ///
  /// [appId] 事项 id（350/337/356/357…）。
  /// [formData] 是 `form_data` 的完整字段 Map（key 为表单 id，如 "1419"）。
  /// [starterDepartId] 发起人部门 id（默认 [kDefaultStarterDepartId]）。
  /// [specialApprovers] 首次提交返回 `e=10100` 后，用户选定的审批人节点列表。
  Future<void> submitMatter(
    String appId,
    Map<String, dynamic> formData, {
    String starterDepartId = kDefaultStarterDepartId,
    List<ServiceApproverSelection>? specialApprovers,
  }) async {
    final data = <String, dynamic>{
      'app_id': appId,
      'node_id': '',
      'form_data': formData,
      'userview': 1,
      if (specialApprovers != null && specialApprovers.isNotEmpty)
        'special_approver': [for (final s in specialApprovers) s.toJson()],
    };
    final body = Uri(
      queryParameters: {
        'data': jsonEncode(data),
        'step': '0',
        'agent_uid': '',
        'starter_depart_id': starterDepartId,
      },
    ).query;
    await _request((client) async {
      // 传输中断或空响应不能证明申请未送达，不能自动重放。
      final request =
          http.Request('POST', Uri.parse('$_base${paths['launch']}'))
            ..headers.addAll(_headers)
            ..body = body;
      final resp = await http.Response.fromStream(
        await client.sendOnce(request),
      );
      if (resp.body.trim().isEmpty) throw const ServiceException('申请响应为空');
      final json = _decodeResponse(resp.body, resp.statusCode);
      final code = json['e']?.toString();
      if (code != '0') {
        final rawMessage = json['m']?.toString().trim();
        final serverMessage = rawMessage != null && rawMessage.isNotEmpty
            ? rawMessage
            : null;
        if (code == '10100') {
          final nodes = ServiceApproverNode.parseList(json['d']);
          if (nodes.isNotEmpty) {
            throw ServiceApproverRequiredException(
              '提交失败，业务码 $code',
              nodes: nodes,
              serverMessage: serverMessage,
            );
          }
        }
        throw ServiceSubmitException(
          '提交失败，业务码 $code',
          serverMessage: serverMessage,
        );
      }
    });
  }

  /// 查询"我的申请"列表。
  ///
  /// [status] 的真实语义（抓包确认）：
  /// - `0`（默认）：全部（服务端查 status in [0,1,2,4,7]）
  /// - `1`：进行中 + 草稿（status in [0,7]）
  /// - `3`：已完成（status in [4]）
  ///
  /// 注意：历史记录的实际 `status` 值为 2（已完成），`inst_status` 为中文状态
  /// （如"已完成"）。列表项含 `app_name`（事项名）、`created`（提交时间）等字段。
  Future<List<Map<String, dynamic>>> fetchMyApplications({
    int status = 0,
    int page = 1,
  }) async {
    final json = await _request((client) async {
      final uri = Uri.parse('$_base${paths['instList']}').replace(
        queryParameters: {
          'p': '$page',
          'page_size': '20',
          'status': '$status',
          'keyword': '',
          'time_lower': '',
          'time_upper': '',
          'y': '',
          'task_name': '',
        },
      );
      final resp = await client.get(uri, headers: _jsonHeaders);
      return _decodeResponse(resp.body, resp.statusCode);
    });
    if (json['e']?.toString() == '0' && json['d'] != null) {
      final d = json['d'];
      if (d is Map && d['list'] is List) {
        return (d['list'] as List).cast<Map<String, dynamic>>();
      }
      if (d is List) return d.cast<Map<String, dynamic>>();
    }
    return const [];
  }
}
