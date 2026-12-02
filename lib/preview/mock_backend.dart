// Backend tiruan WashTrace API untuk "Mode Demo" di halaman login.
// Semua data di memori HP, tidak ada request ke server. Mode demo bisa
// dimatikan saat build: --dart-define=WT_DEMO=false.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../api/business_api.dart';
import '../auth/api_client.dart';
import '../auth/models.dart';
import '../auth/token_store.dart';

const _base = 'https://preview.local/api/v1';

class _PreviewTokenStore extends TokenStore {
  @override
  String? get accessToken => 'preview';
  @override
  Future<void> save(Tokens t) async {}
  @override
  Future<String?> refreshToken() async => 'preview';
  @override
  Future<void> clear() async {}
}

class MockBackend {
  MockBackend({this.latency = const Duration(milliseconds: 250)}) {
    _seed();
  }

  final Duration latency;
  final Map<String, Map<String, dynamic>> _orders = {};
  late Map<String, dynamic> me;
  int _seq = 8826;

  static const services = [
    {
      'id': 'cuci_setrika',
      'name': 'Cuci Setrika',
      'requires_weight': true,
      'workflow': [
        'diterima',
        'dicuci',
        'dikeringkan',
        'disetrika',
        'siap_diambil',
        'selesai',
      ],
    },
    {
      'id': 'cuci_kering',
      'name': 'Cuci Kering',
      'requires_weight': true,
      'workflow': [
        'diterima',
        'dicuci',
        'dikeringkan',
        'siap_diambil',
        'selesai',
      ],
    },
  ];

  static const profiles = {
    'owner': {'id': 'p-owner', 'display_name': 'Owner', 'role': 'owner'},
    'cashier': {'id': 'p-cashier', 'display_name': 'Kasir', 'role': 'cashier'},
    'operational': {
      'id': 'p-op',
      'display_name': 'Dewi',
      'role': 'operational',
      'shift': 'Shift Pagi',
    },
    'customer': {'id': 'p-cust', 'display_name': 'Gissele', 'role': 'customer'},
  };

  BusinessApi apiFor(String role) {
    me = Map<String, dynamic>.from(profiles[role]!);
    final client = MockClient(_handle);
    final auth = ApiClient(
      tokenStore: _PreviewTokenStore(),
      client: client,
      baseUrl: _base,
    );
    return BusinessApi(auth, client: client, baseUrl: _base);
  }

  void _seed() {
    final today = DateTime.now();
    DateTime at(int h, int m) =>
        DateTime(today.year, today.month, today.day, h, m).toUtc();
    void add(
      String id,
      String code,
      String name,
      int grams,
      String status,
      String service, {
      bool paid = false,
      int total = 24000,
    }) {
      final svc = services.firstWhere((s) => s['id'] == service);
      final flow = (svc['workflow'] as List).cast<String>();
      final timeline = <Map<String, dynamic>>[];
      final notes = {
        'diterima': 'cucian telah ditimbang',
        'dicuci': 'Mesin cuci',
        'dikeringkan': 'Mesin pengering',
        'disetrika': 'Setrika uap',
        'siap_diambil': 'Rak pengambilan',
      };
      for (var i = 0; i <= flow.indexOf(status); i++) {
        timeline.add({
          'to_status': flow[i],
          'at': at(10, i * 30).toIso8601String(),
          'note': notes[flow[i]],
        });
      }
      _orders[id] = {
        'id': id,
        'order_number': code,
        'customer_name': name,
        'whatsapp_number': '081234567890',
        'whatsapp_opt_in': true,
        'weight_grams': grams,
        'service': {'id': service, 'name': svc['name'], 'workflow': flow},
        'status': status,
        'version': timeline.length,
        'total_rupiah': total,
        'payment_status': paid ? 'paid' : 'unpaid',
        'estimated_ready_at': at(17, 0).toIso8601String(),
        'created_at': at(10, 0).toIso8601String(),
        'timeline': timeline,
      };
    }

    add('o1', '#ORD-8821', 'Gissele', 3000, 'dikeringkan', 'cuci_setrika');
    add(
      'o2',
      '#ORD-8822',
      'Lupi',
      4000,
      'siap_diambil',
      'cuci_kering',
      paid: true,
      total: 28000,
    );
    add(
      'o3',
      '#ORD-8823',
      'Ory',
      5000,
      'dikeringkan',
      'cuci_setrika',
      total: 40000,
    );
    add(
      'o4',
      '#ORD-8824',
      'Ajeng',
      2000,
      'siap_diambil',
      'cuci_kering',
      total: 14000,
    );
    add('o5', '#ORD-8825', 'Vio', 3000, 'dikeringkan', 'cuci_setrika');
  }

  http.Response _json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  http.Response _ok(Object? data, {Map<String, dynamic>? meta}) =>
      _json(200, {'data': data, 'meta': ?meta, 'request_id': 'preview'});

  http.Response _err(int status, String code, String message) => _json(status, {
    'error': {'code': code, 'message': message},
    'request_id': 'preview',
  });

  List<Map<String, dynamic>> get _list =>
      _orders.values.toList().reversed.toList();

  Map<String, dynamic> _summary(Map<String, dynamic> o) =>
      Map<String, dynamic>.from(o)..remove('timeline');

  Future<http.Response> _handle(http.Request r) async {
    await Future<void>.delayed(latency);
    final path = r.url.path.replaceFirst('/api/v1', '');
    final body = r.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(r.body) as Map<String, dynamic>;
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();

    if (r.method == 'GET' && path == '/me') return _ok(me);
    if (r.method == 'GET' && path == '/services') return _ok(services);
    if (r.method == 'POST' && path == '/me/customer-link-codes') {
      return _ok({
        'link_code': 'K7Q2-9X',
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 15))
            .toUtc()
            .toIso8601String(),
      });
    }
    if (r.method == 'GET' && (path == '/history' || path == '/orders')) {
      final view = r.url.queryParameters['view'];
      final limit = int.tryParse(r.url.queryParameters['limit'] ?? '') ?? 20;
      var items = _list;
      if (view == 'active') {
        items = items.where((o) => o['status'] != 'selesai').toList();
      } else if (view == 'completed') {
        items = items.where((o) => o['status'] == 'selesai').toList();
      }
      return _ok(items.take(limit).map(_summary).toList(), meta: {});
    }
    if (r.method == 'GET' && path == '/operations/queue') {
      final items = _list.where((o) => o['status'] != 'selesai').toList()
        ..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
      return _ok(
        items.map(_summary).toList(),
        meta: {'total_active': items.length},
      );
    }
    if (r.method == 'GET' && path == '/owner/reports/daily') {
      return _ok({'total_rupiah': 1450000, 'orders_count': 23});
    }
    if (r.method == 'GET' && path == '/owner/reports/staff-productivity') {
      return _ok([
        {
          'display_name': 'Staff Angel',
          'shift': 'Shift Pagi',
          'station': 'Operational',
          'completed_count': 17,
          'completion_rate': 1.0,
        },
        {
          'display_name': 'Staff Kevin',
          'shift': 'Shift Siang',
          'station': 'Finishing',
          'completed_count': 20,
          'completion_rate': 1.0,
        },
      ]);
    }
    if (r.method == 'POST' && path == '/orders/resolve-qr') {
      final payload = '${body['qr_payload']}'.trim();
      final o = _orders.values.where(
        (o) =>
            'WT:${o['id']}' == payload ||
            o['order_number'] == payload ||
            '#$payload' == o['order_number'],
      );
      return o.isEmpty
          ? _err(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.')
          : _ok(_summary(o.first));
    }
    if (r.method == 'POST' && path == '/orders') {
      final id = 'o${_seq++}';
      final svc = services.firstWhere((s) => s['id'] == body['service_id']);
      _orders[id] = {
        'id': id,
        'order_number': '#ORD-${_seq - 1}',
        'customer_name': body['customer_name'],
        'whatsapp_number': body['whatsapp_number'],
        'whatsapp_opt_in': body['whatsapp_opt_in'],
        'weight_grams': body['weight_grams'],
        'service': {
          'id': svc['id'],
          'name': svc['name'],
          'workflow': svc['workflow'],
        },
        'status': 'diterima',
        'version': 1,
        'total_rupiah': body['total_rupiah'],
        'payment_status': 'unpaid',
        'estimated_ready_at': body['estimated_ready_at'],
        'notes': body['notes'],
        'timeline': [
          {
            'to_status': 'diterima',
            'at': DateTime.now().toUtc().toIso8601String(),
            'note': 'cucian telah ditimbang',
          },
        ],
      };
      return _json(201, {'data': _orders[id]});
    }
    if (seg.length >= 2 && seg[0] == 'orders') {
      final o = _orders[seg[1]];
      if (o == null) {
        return _err(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
      }
      final action = seg.length > 2 ? seg[2] : null;
      if (r.method == 'GET' && action == null) {
        return _ok({'order': _summary(o), 'timeline': o['timeline']});
      }
      if (r.method == 'GET' && action == 'notification-status') {
        return _ok({'whatsapp_opt_in': o['whatsapp_opt_in'], 'status': 'sent'});
      }
      if (r.method == 'GET' && action == 'label') {
        return _ok({
          'qr_payload': 'WT:${o['id']}',
          'order_number': o['order_number'],
          'customer_name': o['customer_name'],
        });
      }
      if (r.method == 'POST' && action == 'print-events') return _ok({});
      if (r.method == 'POST') {
        if (body['expected_version'] != null &&
            body['expected_version'] != o['version']) {
          return _err(409, 'VERSION_CONFLICT', 'Versi berubah.');
        }
        void move(String status) {
          o['status'] = status;
          (o['timeline'] as List).add({
            'to_status': status,
            'at': DateTime.now().toUtc().toIso8601String(),
            'note': me['display_name'],
          });
        }

        switch (action) {
          case 'transitions':
            move('${body['to_status']}');
          case 'completion':
            if (o['payment_status'] != 'paid') {
              return _err(409, 'PAYMENT_REQUIRED', 'Pesanan belum lunas.');
            }
            move('selesai');
          case 'payment':
            o['payment_status'] = 'paid';
          case 'customer-link':
            break;
          default:
            return _err(404, 'NOT_FOUND', 'Endpoint tidak ada di preview.');
        }
        o['version'] = (o['version'] as int) + 1;
        return _ok(_summary(o));
      }
    }
    return _err(404, 'NOT_FOUND', 'Endpoint tidak ada di preview: $path');
  }
}
