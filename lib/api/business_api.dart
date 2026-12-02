import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../auth/api_client.dart';
import '../auth/models.dart';
import '../config.dart';

/// Client for the WashTrace business API. Its sessions are issued by the
/// separate google-auth-service and refreshed by [ApiClient].
class BusinessApi {
  BusinessApi(this.auth, {http.Client? client, String? baseUrl})
    : _http = client ?? http.Client(),
      _base = (baseUrl ?? washtraceApiBaseUrl).replaceFirst(RegExp(r'/+$'), '');

  final ApiClient auth;
  final http.Client _http;
  final String _base;

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool public = false,
    bool mutation = false,
  }) async {
    final uri = Uri.parse('$_base$path').replace(queryParameters: query);
    Future<dynamic> send(String? token) async {
      final request = http.Request(method, uri)
        ..headers['Accept'] = 'application/json';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      if (token != null && !public) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      if (mutation) request.headers['Idempotency-Key'] = _uuid();
      http.Response response;
      try {
        response = await http.Response.fromStream(
          await _http.send(request).timeout(const Duration(seconds: 20)),
        ).timeout(const Duration(seconds: 20));
      } on Object {
        throw const ApiException(
          code: ApiException.network,
          message: 'Tidak dapat terhubung ke WashTrace API.',
        );
      }
      Map<String, dynamic>? json;
      try {
        json =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      } on Object {
        json = null;
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.statusCode == 204) return null;
        return json?['data'] ?? json;
      }
      final error = json?['error'];
      throw ApiException(
        code: error is Map
            ? (error['code'] as String? ?? 'UNKNOWN')
            : 'UNKNOWN',
        message: error is Map
            ? (error['message'] as String? ?? 'Permintaan gagal.')
            : 'Permintaan gagal (${response.statusCode}).',
        status: response.statusCode,
        requestId: json?['request_id'] as String?,
      );
    }

    return public ? send(null) : auth.authed(send);
  }

  String _uuid() {
    final random = Random.secure();
    final b = List<int>.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<dynamic> health({bool ready = false}) =>
      _request('GET', ready ? '/health/ready' : '/health/live', public: true);
  Future<Map<String, dynamic>> me() async =>
      (await _request('GET', '/me') as Map).cast<String, dynamic>();
  Future<Map<String, dynamic>> updateMe(Map<String, dynamic> fields) async =>
      (await _request('PATCH', '/me', body: fields) as Map)
          .cast<String, dynamic>();
  Future<dynamic> services() => _request('GET', '/services');
  Future<dynamic> orders({Map<String, String>? filters}) =>
      _request('GET', '/orders', query: filters);
  Future<dynamic> history({Map<String, String>? filters}) =>
      _request('GET', '/history', query: filters);
  Future<dynamic> order(String id) =>
      _request('GET', '/orders/${Uri.encodeComponent(id)}');
  Future<dynamic> timeline(String id) =>
      _request('GET', '/orders/${Uri.encodeComponent(id)}/timeline');
  Future<dynamic> label(String id) =>
      _request('GET', '/orders/${Uri.encodeComponent(id)}/label');
  Future<dynamic> notificationStatus(String id) =>
      _request('GET', '/orders/${Uri.encodeComponent(id)}/notification-status');
  Future<dynamic> operationsQueue({Map<String, String>? filters}) =>
      _request('GET', '/operations/queue', query: filters);
  Future<dynamic> createOrder(Map<String, dynamic> body) =>
      _request('POST', '/orders', body: body, mutation: true);
  Future<dynamic> resolveQr(String qrPayload) =>
      _request('POST', '/orders/resolve-qr', body: {'qr_payload': qrPayload});
  Future<dynamic> transitionOrder(
    String id,
    String status,
    int expectedVersion, {
    String? note,
  }) => _request(
    'POST',
    '/orders/${Uri.encodeComponent(id)}/transitions',
    body: {
      'to_status': status,
      'expected_version': expectedVersion,
      'note': ?note,
    },
    mutation: true,
  );
  Future<dynamic> completeOrder(String id, int expectedVersion) => _request(
    'POST',
    '/orders/${Uri.encodeComponent(id)}/completion',
    body: {'expected_version': expectedVersion},
    mutation: true,
  );
  Future<dynamic> customerLink(String id, String code, int expectedVersion) =>
      _request(
        'POST',
        '/orders/${Uri.encodeComponent(id)}/customer-link',
        body: {'customer_link_code': code, 'expected_version': expectedVersion},
        mutation: true,
      );
  Future<dynamic> payment(
    String id,
    int amountRupiah,
    String method,
    int expectedVersion, {
    String? reference,
  }) => _request(
    'POST',
    '/orders/${Uri.encodeComponent(id)}/payment',
    body: {
      'amount_rupiah': amountRupiah,
      'method': method,
      'expected_version': expectedVersion,
      'reference': ?reference,
    },
    mutation: true,
  );
  Future<dynamic> printEvent(
    String id,
    String outcome, {
    String? deviceLabel,
  }) => _request(
    'POST',
    '/orders/${Uri.encodeComponent(id)}/print-events',
    body: {'outcome': outcome, 'device_label': ?deviceLabel},
    mutation: true,
  );
  Future<dynamic> customerLinkCode() => _request(
    'POST',
    '/me/customer-link-codes',
    body: const {},
    mutation: true,
  );
  Future<dynamic> dailyReport({String? date}) => _request(
    'GET',
    '/owner/reports/daily',
    query: date == null ? null : {'date': date},
  );
  Future<dynamic> staffProductivity({String? date}) => _request(
    'GET',
    '/owner/reports/staff-productivity',
    query: date == null ? null : {'date': date},
  );

  void close() => _http.close();
}
