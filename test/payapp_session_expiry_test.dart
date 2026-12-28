import 'dart:convert';

import 'package:bugaoshan/scu_backend/core/api_request.dart';
import 'package:bugaoshan/scu_backend/payapp/balance_query_service.dart';
import 'package:bugaoshan/scu_backend/core/scu_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const loginTimeoutHtml = '''
    <!doctype html>
    <html>
      <head><title>登录超时</title></head>
      <body>
        <form action="/eleFees/oauth/airWarrant"></form>
        <form action="/eleFees/oauth/lightWarrant"></form>
      </body>
    </html>
  ''';
  const campusJson =
      '{"respCode":"00","data":{"datas":[{"name":"江安","code":"01"}]}}';

  test('known PayApp login redirect is treated as unauthenticated', () async {
    final client = MockClient(
      (request) async => http.Response(
        '',
        302,
        headers: {'location': 'http://payapp.scu.edu.cn/eleFees/index.html'},
        request: request,
      ),
    );

    await expectLater(
      BalanceQueryService().getCampus(client),
      throwsA(isA<UnauthenticatedException>()),
    );
  });

  test('login timeout page triggers one authentication recovery', () async {
    final clients = <http.Client>[
      _responseClient(loginTimeoutHtml, contentType: 'text/html;charset=UTF-8'),
      _responseClient(campusJson, contentType: 'application/json'),
    ];
    var getClientCalls = 0;
    var invalidations = 0;
    final service = BalanceQueryService();

    final campus = await retryOnUnauthenticated(
      () async => clients[getClientCalls++],
      service.getCampus,
      invalidate: () => invalidations++,
    );

    expect(campus.single.code, '01');
    expect(getClientCalls, 2);
    expect(invalidations, 1);
  });

  test('a second login timeout page is not retried indefinitely', () async {
    final clients = <http.Client>[
      _responseClient(loginTimeoutHtml, contentType: 'text/html'),
      _responseClient(loginTimeoutHtml, contentType: 'text/html'),
    ];
    var getClientCalls = 0;
    var invalidations = 0;
    final service = BalanceQueryService();

    await expectLater(
      retryOnUnauthenticated(
        () async => clients[getClientCalls++],
        service.getCampus,
        invalidate: () => invalidations++,
      ),
      throwsA(isA<UnauthenticatedException>()),
    );
    expect(getClientCalls, 2);
    expect(invalidations, 1);
  });

  test('ordinary business HTML is not mistaken for session expiry', () async {
    final client = _responseClient(
      '<html><title>系统维护</title><body>请稍后再试</body></html>',
      contentType: 'text/html',
    );
    var getClientCalls = 0;
    var invalidations = 0;
    final service = BalanceQueryService();

    await expectLater(
      retryOnUnauthenticated(
        () async {
          getClientCalls++;
          return client;
        },
        service.getCampus,
        invalidate: () => invalidations++,
      ),
      throwsA(isA<BalanceQueryException>()),
    );
    expect(getClientCalls, 1);
    expect(invalidations, 0);
  });

  test(
    'session-status error header triggers UnauthenticatedException',
    () async {
      final client = MockClient(
        (request) async => http.Response(
          '{"respCode":"99","respDesc":"session error"}',
          200,
          headers: {
            'content-type': 'application/json',
            'session-status': 'error',
          },
          request: request,
        ),
      );

      await expectLater(
        BalanceQueryService().queryOrder(
          client,
          cusNo: '2026000000001',
          type: 2,
        ),
        throwsA(isA<UnauthenticatedException>()),
      );
    },
  );

  test(
    'queryOrder parses pagination, orderState and Beijing timestamp',
    () async {
      final client = MockClient(
        (request) async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'respCode': '00',
              'respDesc': '成功',
              'data': {
                'pageIndex': 1,
                'pageSize': 6,
                'total': 2,
                'pages': 1,
                'rows': [
                  {
                    'rechargeAmt': '1.00',
                    'feeName': '江安校区-西园7舍-6单元-501C',
                    'orderNo': 'E20261217002243501143',
                    'orderState': 1,
                    'rechargeDate': '2026-12-17 00:22:44',
                    'cusNo': '2026000000001',
                    'cusName': '测试同学',
                  },
                  {
                    'rechargeAmt': '0.00',
                    'feeName': '江安校区-西园7舍-6单元-501C',
                    'orderNo': 'E20261211001857490595',
                    'orderState': 3,
                    'rechargeDate': '2026-12-11 00:18:58',
                    'cusNo': '2026000000001',
                    'cusName': '测试同学',
                  },
                ],
              },
            }),
          ),
          200,
          headers: {'content-type': 'application/json;charset=UTF-8'},
          request: request,
        ),
      );

      final page = await BalanceQueryService().queryOrder(
        client,
        cusNo: '2026000000001',
        type: 2,
      );
      expect(page.total, 2);
      expect(page.pages, 1);
      expect(page.rows, hasLength(2));
      expect(page.rows[0].orderNo, 'E20261217002243501143');
      expect(page.rows[0].rechargeAmt, closeTo(1.0, 1e-9));
      expect(page.rows[0].orderState, 1);
      // 北京时间 2026-12-17 00:22:44 → UTC 2026-12-16 16:22:44
      expect(page.rows[0].timestamp, DateTime.utc(2026, 12, 16, 16, 22, 44));
      expect(page.rows[1].orderState, 3);
    },
  );
}

MockClient _responseClient(String body, {required String contentType}) {
  return MockClient(
    (request) async => http.Response.bytes(
      utf8.encode(body),
      200,
      headers: {'content-type': contentType},
      request: request,
    ),
  );
}
