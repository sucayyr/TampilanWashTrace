import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../auth/api_client.dart';
import '../auth/models.dart';
import '../config.dart';
import 'models.dart';

/// Client for the WashTrace business API (https://washtrace.nxt.my.id/docs).
/// Its sessions are issued by the separate google-auth-service and refreshed
/// by [ApiClient].
///
/// Every mutation sends one `Idempotency-Key` per logical operation. The key
/// is generated once per call (not per HTTP attempt), so the automatic retry
/// after a token refresh reuses it. Pass the same [idempotencyKey] when the
/// user retries an operation after a network error, so the server can replay
/// it instead of creating a duplicate.
class BusinessApi {
  BusinessApi(this.auth, {http.Client? client, String? baseUrl})
    : _http = client ?? http.Client(),
      _base = (baseUrl ?? washtraceApiBaseUrl).replaceFirst(RegExp(r'/+$'), '');

  final ApiClient auth;
  final http.Client _http;
  final String _base;

  static const _timeout = Duration(seconds: 20);

  /// Returns the response `data`, or the whole envelope (`data` + `meta`)
  /// when [envelope] is true.
  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool public = false,
    bool mutation = false,
    String? idempotencyKey,
    bool envelope = false,
  }) async {
    final q = {
      for (final e in (query ?? const <String, String>{}).entries)
        if (e.value.isNotEmpty) e.key: e.value,
    };
    final uri = Uri.parse('$_base$path')
        .replace(queryParameters: q.isEmpty ? null : q);
    final key = mutation ? (idempotencyKey ?? newIdempotencyKey()) : null;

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
      if (key != null) request.headers['Idempotency-Key'] = key;
      http.Response response;
      try {
        response = await http.Response.fromStream(
          await _http.send(request).timeout(_timeout),
        ).timeout(_timeout);
      } on Object {
        throw const ApiException(
          code: ApiException.network,
          message: 'Tidak dapat terhubung ke WashTrace API.',
        );
      }
      if (response.statusCode == 204) return null;
      Map<String, dynamic>? json;
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) json = decoded;
      } on Object {
        json = null;
      }
      final requestId =
          json?['request_id'] as String? ?? response.headers['x-request-id'];
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (json == null) {
          throw ApiException(
            code: 'BAD_RESPONSE',
            message: 'Respons WashTrace API tidak dikenali.',
            status: response.statusCode,
            requestId: requestId,
          );
        }
        return envelope ? json : json['data'];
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
        requestId: requestId,
        fields: error is Map && error['fields'] is Map
            ? (error['fields'] as Map).map(
                (k, v) => MapEntry(k.toString(), v.toString()),
              )
            : null,
      );
    }

    return public ? send(null) : auth.authed(send);
  }

  static String _id(String id) => Uri.encodeComponent(id);

  static String date(DateTime? d) => d == null
      ? ''
      : '${d.year.toString().padLeft(4, '0')}-'
            '${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}';

  // ---------------- Health / profil ----------------

  Future<dynamic> health({bool ready = false}) =>
      _request('GET', ready ? '/health/ready' : '/health/live', public: true);

  Future<Map<String, dynamic>> me() async =>
      asJson(await _request('GET', '/me'));

  Future<Map<String, dynamic>> updateMe(Map<String, dynamic> fields) async =>
      asJson(await _request('PATCH', '/me', body: fields));

  /// Kode penghubung akun (customer); hanya ditampilkan sekali.
  Future<LinkCode> customerLinkCode({String? idempotencyKey}) async =>
      LinkCode.fromJson(
        asJson(
          await _request(
            'POST',
            '/me/customer-link-codes',
            body: const {},
            mutation: true,
            idempotencyKey: idempotencyKey,
          ),
        ),
      );

  // ---------------- Layanan & pesanan ----------------

  Future<List<Service>> services() async {
    final d = await _request('GET', '/services');
    final list = d is List
        ? d
        : (d is Map ? (d['services'] ?? d['items'] ?? const []) : const []);
    return (list as List)
        .whereType<Map>()
        .map((e) => Service.fromJson(Map<String, dynamic>.from(e)))
        .where((s) => s.id.isNotEmpty)
        .toList();
  }

  Map<String, String> _filters({
    String? view,
    String? status,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? q,
    int? limit,
    String? cursor,
  }) => {
    'view': view ?? '',
    'status': status ?? '',
    'date_from': date(dateFrom),
    'date_to': date(dateTo),
    'q': q ?? '',
    'limit': limit?.toString() ?? '',
    'cursor': cursor ?? '',
  };

  Future<PageResult<Order>> orders({
    String? view,
    String? status,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? q,
    int? limit,
    String? cursor,
  }) async => orderPage(
    await _request(
      'GET',
      '/orders',
      query: _filters(
        view: view,
        status: status,
        dateFrom: dateFrom,
        dateTo: dateTo,
        q: q,
        limit: limit,
        cursor: cursor,
      ),
      envelope: true,
    ),
  );

  Future<PageResult<Order>> history({
    String? view,
    String? status,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? q,
    int? limit,
    String? cursor,
  }) async => orderPage(
    await _request(
      'GET',
      '/history',
      query: _filters(
        view: view,
        status: status,
        dateFrom: dateFrom,
        dateTo: dateTo,
        q: q,
        limit: limit,
        cursor: cursor,
      ),
      envelope: true,
    ),
  );

  Future<Order> order(String id) async =>
      Order.fromJson(asJson(await _request('GET', '/orders/${_id(id)}')));

  Future<List<TimelineEntry>> timeline(String id) async {
    final d = await _request('GET', '/orders/${_id(id)}/timeline');
    final list = d is List
        ? d
        : (d is Map ? (d['timeline'] ?? d['items'] ?? const []) : const []);
    return (list as List)
        .whereType<Map>()
        .map((e) => TimelineEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<Map<String, dynamic>> label(String id) async =>
      asJson(await _request('GET', '/orders/${_id(id)}/label'));

  Future<Map<String, dynamic>> notificationStatus(String id) async =>
      asJson(await _request('GET', '/orders/${_id(id)}/notification-status'));

  Future<Order> createOrder(NewOrder input, {String? idempotencyKey}) async =>
      Order.fromJson(
        asJson(
          await _request(
            'POST',
            '/orders',
            body: input.toJson(),
            mutation: true,
            idempotencyKey: idempotencyKey,
          ),
        ),
      );

  Future<Map<String, dynamic>> printEvent(
    String id, {
    required bool printed,
    String? deviceLabel,
    String? idempotencyKey,
  }) async => asJson(
    await _request(
      'POST',
      '/orders/${_id(id)}/print-events',
      body: {
        'outcome': printed ? 'printed' : 'failed',
        if (deviceLabel != null && deviceLabel.isNotEmpty)
          'device_label': deviceLabel,
      },
      mutation: true,
      idempotencyKey: idempotencyKey,
    ),
  );

  Future<Order> customerLink(
    String id, {
    required String code,
    required int expectedVersion,
    String? idempotencyKey,
  }) async => Order.fromJson(
    asJson(
      await _request(
        'POST',
        '/orders/${_id(id)}/customer-link',
        body: {'customer_link_code': code, 'expected_version': expectedVersion},
        mutation: true,
        idempotencyKey: idempotencyKey,
      ),
    ),
  );

  /// [method]: `cash` | `manual_transfer`.
  Future<Map<String, dynamic>> payment(
    String id, {
    required int amountRupiah,
    required String method,
    required int expectedVersion,
    String? reference,
    String? idempotencyKey,
  }) async => asJson(
    await _request(
      'POST',
      '/orders/${_id(id)}/payment',
      body: {
        'amount_rupiah': amountRupiah,
        'method': method,
        'expected_version': expectedVersion,
        if (reference != null && reference.isNotEmpty) 'reference': reference,
      },
      mutation: true,
      idempotencyKey: idempotencyKey,
    ),
  );

  // ---------------- Operasional ----------------

  Future<Order> resolveQr(String qrPayload) async => Order.fromJson(
    asJson(
      await _request(
        'POST',
        '/orders/resolve-qr',
        body: {'qr_payload': qrPayload},
      ),
    ),
  );

  Future<PageResult<Order>> operationsQueue({
    String? status,
    int? limit,
    String? cursor,
  }) async => orderPage(
    await _request(
      'GET',
      '/operations/queue',
      query: {
        'status': status ?? '',
        'limit': limit?.toString() ?? '',
        'cursor': cursor ?? '',
      },
      envelope: true,
    ),
  );

  Future<Order> transitionOrder(
    String id, {
    required String toStatus,
    required int expectedVersion,
    String? note,
    String? idempotencyKey,
  }) async => Order.fromJson(
    asJson(
      await _request(
        'POST',
        '/orders/${_id(id)}/transitions',
        body: {
          'to_status': toStatus,
          'expected_version': expectedVersion,
          if (note != null && note.isNotEmpty) 'note': note,
        },
        mutation: true,
        idempotencyKey: idempotencyKey,
      ),
    ),
  );

  Future<Order> completeOrder(
    String id, {
    required int expectedVersion,
    String? idempotencyKey,
  }) async => Order.fromJson(
    asJson(
      await _request(
        'POST',
        '/orders/${_id(id)}/completion',
        body: {'expected_version': expectedVersion},
        mutation: true,
        idempotencyKey: idempotencyKey,
      ),
    ),
  );

  // ---------------- Owner ----------------

  Future<Map<String, dynamic>> dailyReport({DateTime? day}) async {
    final d = await _request(
      'GET',
      '/owner/reports/daily',
      query: {'date': date(day)},
    );
    return d is Map ? Map<String, dynamic>.from(d) : {'items': d};
  }

  Future<List<Map<String, dynamic>>> staffProductivity({DateTime? day}) async {
    final d = await _request(
      'GET',
      '/owner/reports/staff-productivity',
      query: {'date': date(day)},
    );
    final list = d is List
        ? d
        : (d is Map
              ? (d['items'] ?? d['staff'] ?? d['rows'] ?? const [])
              : const []);
    return (list as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  void close() => _http.close();
}

final _rng = Random.secure();

/// UUID v4 untuk header `Idempotency-Key`.
String newIdempotencyKey() {
  final b = List<int>.generate(16, (_) => _rng.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// Cast data respons ke map; error bila bentuknya tidak sesuai.
Map<String, dynamic> asJson(dynamic d) {
  if (d is Map) return Map<String, dynamic>.from(d);
  throw const ApiException(
    code: 'BAD_RESPONSE',
    message: 'Respons WashTrace API tidak dikenali.',
  );
}

/// Envelope daftar → [PageResult]. Mendukung `data` berupa list, atau map
/// dengan `items`/`orders`; cursor dan total dari `meta`.
PageResult<Order> orderPage(dynamic envelope) {
  final env = envelope is Map ? Map<String, dynamic>.from(envelope) : {};
  final d = env['data'];
  var list = const <dynamic>[];
  final meta = <String, dynamic>{
    if (env['meta'] is Map) ...Map<String, dynamic>.from(env['meta'] as Map),
  };
  if (d is List) {
    list = d;
  } else if (d is Map) {
    final l = d['items'] ?? d['orders'] ?? d['results'];
    if (l is List) list = l;
    if (d['meta'] is Map) meta.addAll(Map<String, dynamic>.from(d['meta']));
    for (final k in const ['next_cursor', 'total_active', 'total']) {
      if (d[k] != null) meta[k] = d[k];
    }
  }
  return PageResult(
    items: list
        .whereType<Map>()
        .map((e) => Order.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    nextCursor: meta['next_cursor']?.toString(),
    meta: meta,
  );
}
