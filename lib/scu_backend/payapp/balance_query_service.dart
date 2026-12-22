import 'package:bugaoshan/utils/app_log.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:bugaoshan/utils/beijing_time.dart';
import 'package:bugaoshan/utils/constants.dart';
import 'package:bugaoshan/utils/json_utils.dart';

class BalanceQueryService {
  static const String _tag = 'BalanceQueryService';

  static const _base = 'https://payapp.scu.edu.cn/eleFees';

  static final Map<String, String> _headers = {
    'Accept': 'application/json, text/plain, */*',
    'Content-Type': 'application/json;charset=UTF-8',
    'Origin': _base,
    'Referer': _base,
    'User-Agent': kDefaultUserAgent,
  };

  Future<List<CampusItem>> getCampus(http.Client client) async {
    final resp = await client.post(
      Uri.parse('$_base/electric/getCampus'),
      headers: _headers,
      body: '{}',
    );
    final json = _decodeResponse(resp, 'getCampus');
    if (json['respCode'] != '00') {
      throw BalanceQueryException(json['respDesc'] ?? '获取校区失败');
    }
    final datas =
        (json['data'] as Map<String, dynamic>?)?['datas'] as List? ?? [];
    return datas
        .map((e) => CampusItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<BuildingItem>> getArchitecture(
    http.Client client,
    String schoolCode,
  ) async {
    final resp = await client.post(
      Uri.parse('$_base/electric/getArchitecture'),
      headers: _headers,
      body: jsonEncode({'schoolCode': schoolCode}),
    );
    final json = _decodeResponse(resp, 'getArchitecture');
    if (json['respCode'] != '00') {
      throw BalanceQueryException(json['respDesc'] ?? '获取楼栋失败');
    }
    final datas =
        (json['data'] as Map<String, dynamic>?)?['datas'] as List? ?? [];
    return datas
        .map((e) => BuildingItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<UnitItem>> getUnit(
    http.Client client,
    String schoolCode,
    String regCode,
  ) async {
    final resp = await client.post(
      Uri.parse('$_base/electric/getUnit'),
      headers: _headers,
      body: jsonEncode({'schoolCode': schoolCode, 'regCode': regCode}),
    );
    final json = _decodeResponse(resp, 'getUnit');
    if (json['respCode'] != '00') {
      throw BalanceQueryException(json['respDesc'] ?? '获取单元失败');
    }
    final datas =
        (json['data'] as Map<String, dynamic>?)?['datas'] as List? ?? [];
    return datas
        .map((e) => UnitItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> verificationRoom(
    http.Client client,
    String cusNo,
    int type,
    String cusName,
    String schoolCode,
    String regCode,
    String unitCode,
    String roomNo,
  ) async {
    final resp = await client.post(
      Uri.parse('$_base/electric/verificationRoom'),
      headers: _headers,
      body: jsonEncode({
        'cusNo': cusNo,
        'type': type,
        'cusName': cusName,
        'schoolCode': schoolCode,
        'regCode': regCode,
        'unitCode': unitCode,
        'roomNo': roomNo,
      }),
    );
    final json = _decodeResponse(resp, 'verificationRoom');
    if (json['respCode'] != '00') {
      throw BalanceQueryException(json['respDesc'] ?? '验证房间失败');
    }
    return (json['data'] as Map<String, dynamic>?)?['status'] == true;
  }

  Future<RoomInfo> queryRoomInfo(
    http.Client client,
    String cusNo,
    int type,
    String cusName,
  ) async {
    final resp = await client.post(
      Uri.parse('$_base/electric/queryRoomInfo'),
      headers: _headers,
      body: jsonEncode({'cusNo': cusNo, 'type': type, 'cusName': cusName}),
    );
    final json = _decodeResponse(resp, 'queryRoomInfo');
    if (json['respCode'] != '00') {
      throw BalanceQueryException(json['respDesc'] ?? '查询失败');
    }
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw BalanceQueryException('查询数据为空');
    }
    return RoomInfo.fromJson(data);
  }

  Future<OrderPage> queryOrder(
    http.Client client, {
    required String cusNo,
    required int type,
    int pageIndex = 1,
    int pageSize = 20,
  }) async {
    final resp = await client.post(
      Uri.parse('$_base/electric/queryOrder'),
      headers: _headers,
      body: jsonEncode({
        'pageIndex': pageIndex,
        'pageSize': pageSize,
        'cusNo': cusNo,
        'type': type,
      }),
    );
    final json = _decodeResponse(resp, 'queryOrder');
    if (json['respCode'] != '00') {
      throw BalanceQueryException(json['respDesc'] ?? '获取充值记录失败');
    }
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null) {
      return OrderPage(
        pageIndex: pageIndex,
        pageSize: pageSize,
        total: 0,
        pages: 0,
        rows: const [],
      );
    }
    return OrderPage.fromJson(data);
  }

  Map<String, dynamic> _decodeResponse(http.Response response, String api) {
    if (_hasSessionErrorHeader(response) ||
        _isAuthenticationRedirect(response) ||
        _isPayAppLoginTimeoutPage(response)) {
      throw const UnauthenticatedException('缴费平台登录状态已失效');
    }
    return parseJson(
      response.body,
      api,
      (message) => BalanceQueryException(message),
    );
  }

  bool _hasSessionErrorHeader(http.Response response) {
    for (final entry in response.headers.entries) {
      if (entry.key.toLowerCase() == 'session-status' &&
          entry.value.trim().toLowerCase() == 'error') {
        return true;
      }
    }
    return false;
  }

  bool _isAuthenticationRedirect(http.Response response) {
    if (response.statusCode < 300 || response.statusCode >= 400) return false;
    final location = response.headers['location'];
    if (location == null || location.isEmpty) return false;

    try {
      final requestUrl = response.request?.url ?? Uri.parse(_base);
      return _isKnownAuthenticationTarget(requestUrl.resolve(location));
    } on FormatException catch (error, stackTrace) {
      AppLog.e(_tag, '解析缴费平台重定向地址失败', error: error, stackTrace: stackTrace);
      return false;
    }
  }

  bool _isKnownAuthenticationTarget(Uri target) {
    if (target.host.toLowerCase() != 'payapp.scu.edu.cn') return false;
    return const {
      '/eleFees/index.html',
      '/eleFees/oauth/airWarrant',
      '/eleFees/oauth/lightWarrant',
    }.contains(target.path);
  }

  bool _isPayAppLoginTimeoutPage(http.Response response) {
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    final decodedUtf8 = utf8.decode(response.bodyBytes, allowMalformed: true);
    for (final body in {response.body, decodedUtf8}) {
      final lowerBody = body.toLowerCase();
      final looksLikeHtml =
          contentType.contains('text/html') ||
          lowerBody.contains('<html') ||
          lowerBody.contains('<!doctype html');
      final hasWarrantForm =
          lowerBody.contains('/elefees/oauth/airwarrant') ||
          lowerBody.contains('/elefees/oauth/lightwarrant');
      if (looksLikeHtml && body.contains('登录超时') && hasWarrantForm) {
        return true;
      }
    }
    return false;
  }
}

class CampusItem {
  final String name;
  final String code;

  CampusItem({required this.name, required this.code});

  factory CampusItem.fromJson(Map<String, dynamic> json) {
    return CampusItem(
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
    );
  }
}

class BuildingItem {
  final String name;
  final String code;

  BuildingItem({required this.name, required this.code});

  factory BuildingItem.fromJson(Map<String, dynamic> json) {
    return BuildingItem(
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
    );
  }
}

class UnitItem {
  final String name;
  final String code;

  UnitItem({required this.name, required this.code});

  factory UnitItem.fromJson(Map<String, dynamic> json) {
    return UnitItem(
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
    );
  }
}

class RoomInfo {
  final String? type;
  final String cusNo;
  final String? cusName;
  final String roomNo;
  final String schoolName;
  final String regName;
  final String unitName;
  final String price;
  final String balance;

  RoomInfo({
    this.type,
    required this.cusNo,
    this.cusName,
    required this.roomNo,
    required this.schoolName,
    required this.regName,
    required this.unitName,
    required this.price,
    required this.balance,
  });

  factory RoomInfo.fromJson(Map<String, dynamic> json) {
    return RoomInfo(
      type: json['type']?.toString(),
      cusNo: json['cusNo']?.toString() ?? '',
      cusName: json['cusName']?.toString(),
      roomNo: json['roomNo']?.toString() ?? '',
      schoolName: json['schoolName']?.toString() ?? '',
      regName: json['regName']?.toString() ?? '',
      unitName: json['unitName']?.toString() ?? '',
      price: json['price']?.toString() ?? '',
      balance: json['balance']?.toString() ?? '',
    );
  }
}

class OrderPage {
  final int pageIndex;
  final int pageSize;
  final int total;
  final int pages;
  final List<RechargeOrderItem> rows;

  const OrderPage({
    required this.pageIndex,
    required this.pageSize,
    required this.total,
    required this.pages,
    required this.rows,
  });

  factory OrderPage.fromJson(Map<String, dynamic> json) {
    final rawRows = json['rows'] as List? ?? const [];
    return OrderPage(
      pageIndex: safeInt(json['pageIndex'], fallback: 1),
      pageSize: safeInt(json['pageSize'], fallback: 6),
      total: safeInt(json['total']),
      pages: safeInt(json['pages']),
      rows: rawRows
          .whereType<Map>()
          .map(
            (e) => RechargeOrderItem.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
    );
  }
}

class RechargeOrderItem {
  final String orderNo;
  final String feeName;
  final double rechargeAmt;
  final int orderState;
  final String rechargeDateRaw;
  final DateTime? timestamp;
  final String cusNo;
  final String cusName;

  const RechargeOrderItem({
    required this.orderNo,
    required this.feeName,
    required this.rechargeAmt,
    required this.orderState,
    required this.rechargeDateRaw,
    required this.timestamp,
    required this.cusNo,
    required this.cusName,
  });

  factory RechargeOrderItem.fromJson(Map<String, dynamic> json) {
    final dateRaw = safeString(json['rechargeDate']);
    return RechargeOrderItem(
      orderNo: safeString(json['orderNo']),
      feeName: safeString(json['feeName']),
      rechargeAmt: safeDouble(json['rechargeAmt']),
      orderState: safeInt(json['orderState']),
      rechargeDateRaw: dateRaw,
      timestamp: parseBeijingDateTime(dateRaw),
      cusNo: safeString(json['cusNo']),
      cusName: safeString(json['cusName']),
    );
  }
}

class BalanceQueryException implements Exception {
  final String message;
  BalanceQueryException(this.message);

  @override
  String toString() => message;
}

class BalanceQueryAuthException implements Exception {
  final String message;
  BalanceQueryAuthException(this.message);

  @override
  String toString() => message;
}
