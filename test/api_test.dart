import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:washtrace/api/business_api.dart';
import 'package:washtrace/api/errors.dart';
import 'package:washtrace/api/models.dart';
import 'package:washtrace/auth/api_client.dart';
import 'package:washtrace/auth/models.dart';
import 'package:washtrace/auth/token_store.dart';

class MemoryTokenStore extends TokenStore {
  String? access;
  String? refresh = 'r1';
  int clears = 0;

  @override
  String? get accessToken => access;

  @override
  Future<void> save(Tokens t) async {
    access = t.accessToken;
    refresh = t.refreshToken;
  }

  @override
  Future<String?> refreshToken() async => refresh;

  @override
  Future<void> clear() async {
    clears++;
    access = null;
    refresh = null;
  }
}

http.Response json(int status, Object body, {Map<String, String>? headers}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json', ...?headers},
    );

Map<String, dynamic> tokens(String access) => {
  'tokens': {
    'access_token': access,
    'expires_in': 900,
    'refresh_token': 'r2',
    'refresh_expires_at': '2099-01-01T00:00:00.000Z',
  },
};

void main() {
  late MemoryTokenStore store;
  late List<http.Request> requests;

  BusinessApi build(Future<http.Response> Function(http.Request) handler) {
    requests = [];
    final client = MockClient((r) {
      requests.add(r);
      return handler(r);
    });
    final auth = ApiClient(
      tokenStore: store,
      client: client,
      baseUrl: 'https://auth.test/api/v1',
    );
    return BusinessApi(auth, client: client, baseUrl: 'https://wt.test/api/v1');
  }

  setUp(() => store = MemoryTokenStore());

  test('refreshes once on ACCESS_TOKEN_EXPIRED and retries GET /me', () async {
    store.access = 'old';
    final api = build((r) async {
      if (r.url.path.endsWith('/auth/refresh')) {
        return json(200, {'data': tokens('new')});
      }
      if (r.headers['authorization'] == 'Bearer old') {
        return json(401, {
          'error': {'code': 'ACCESS_TOKEN_EXPIRED', 'message': 'x'},
        });
      }
      return json(200, {
        'data': {'id': 'u1', 'display_name': 'Dewi', 'role': 'operational'},
      });
    });

    final me = Profile.fromJson(await api.me());
    expect(me.role, Role.operational);
    expect(requests.map((r) => r.url.path).toList(), [
      '/api/v1/me',
      '/api/v1/auth/refresh',
      '/api/v1/me',
    ]);
    expect(requests.last.headers['authorization'], 'Bearer new');
  });

  test('parallel requests share a single refresh', () async {
    final api = build((r) async {
      if (r.url.path.endsWith('/auth/refresh')) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return json(200, {'data': tokens('a')});
      }
      return json(200, {'data': <Object>[]});
    });
    await Future.wait([api.services(), api.services(), api.services()]);
    expect(
      requests.where((r) => r.url.path.endsWith('/auth/refresh')).length,
      1,
    );
  });

  test('REFRESH_TOKEN_INVALID clears stored session', () async {
    final api = build(
      (r) async => json(401, {
        'error': {'code': 'REFRESH_TOKEN_INVALID', 'message': 'x'},
      }),
    );
    await expectLater(api.me(), throwsA(isA<ApiException>()));
    expect(store.clears, 1);
  });

  test(
    'mutation retry after token refresh reuses the same Idempotency-Key',
    () async {
      store.access = 'old';
      final api = build((r) async {
        if (r.url.path.endsWith('/auth/refresh')) {
          return json(200, {'data': tokens('new')});
        }
        if (r.headers['authorization'] == 'Bearer old') {
          return json(401, {
            'error': {'code': 'ACCESS_TOKEN_EXPIRED', 'message': 'x'},
          });
        }
        return json(200, {
          'data': {'id': 'o1', 'status': 'dicuci', 'version': 2},
        });
      });
      await api.transitionOrder('o1', toStatus: 'dicuci', expectedVersion: 1);
      final posts = requests
          .where(
            (r) => r.method == 'POST' && r.url.path.endsWith('/transitions'),
          )
          .toList();
      expect(posts, hasLength(2));
      expect(
        posts[0].headers['idempotency-key'],
        posts[1].headers['idempotency-key'],
      );
      expect(jsonDecode(posts[1].body), {
        'to_status': 'dicuci',
        'expected_version': 1,
      });
    },
  );

  test('POST /orders sends caller key and spec body', () async {
    store.access = 'a';
    final api = build(
      (r) async => json(201, {
        'data': {
          'id': 'o1',
          'order_number': 'WT-0001',
          'status': 'diterima',
          'version': 1,
          'total_rupiah': 24000,
        },
      }),
    );
    final order = await api.createOrder(
      NewOrder(
        customerName: 'Gissele',
        whatsappNumber: '0851',
        whatsappOptIn: true,
        weightGrams: 3000,
        serviceId: 'cuci_setrika',
        estimatedReadyAt: DateTime.utc(2026, 12, 4, 9),
        totalRupiah: 24000,
        notes: '',
      ),
      idempotencyKey: '11111111-1111-4111-8111-111111111111',
    );
    final r = requests.single;
    expect(r.url.toString(), 'https://wt.test/api/v1/orders');
    expect(
      r.headers['idempotency-key'],
      '11111111-1111-4111-8111-111111111111',
    );
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    expect(body['weight_grams'], 3000);
    expect(body['estimated_ready_at'], '2026-12-04T09:00:00.000Z');
    expect(body.containsKey('notes'), isFalse);
    expect(order.displayCode, 'WT-0001');
  });

  test('queue keeps meta.total_active and drops empty query params', () async {
    store.access = 'a';
    final api = build(
      (r) async => json(200, {
        'data': [
          {'id': 'o1', 'status': 'dikeringkan', 'version': 3},
        ],
        'meta': {'total_active': 7, 'next_cursor': 'c2'},
      }),
    );
    final page = await api.operationsQueue(limit: 50);
    expect(requests.single.url.queryParameters, {'limit': '50'});
    expect(page.items.single.status, 'dikeringkan');
    expect(page.totalActive, 7);
    expect(page.nextCursor, 'c2');
  });

  test(
    'error envelope maps to ApiException with fields; GET has no key',
    () async {
      store.access = 'a';
      final api = build(
        (r) async => json(400, {
          'error': {
            'code': 'VALIDATION_ERROR',
            'message': 'bad',
            'fields': {'weight_grams': 'wajib'},
          },
          'request_id': 'rid',
        }),
      );
      try {
        await api.orders();
        fail('should throw');
      } on ApiException catch (e) {
        expect(e.code, 'VALIDATION_ERROR');
        expect(e.fields, {'weight_grams': 'wajib'});
        expect(e.requestId, 'rid');
        expect(apiErrorText(e), contains('weight_grams'));
      }
      expect(requests.single.headers.containsKey('idempotency-key'), isFalse);
    },
  );

  test('Order.fromJson handles nested detail shape', () {
    final o = Order.fromJson({
      'order': {
        'id': 'o1',
        'status': 'dikeringkan',
        'service': {
          'name': 'Cuci Kering',
          'workflow': ['diterima', 'dicuci', 'dikeringkan', 'siap_diambil'],
        },
        'payment': {'status': 'paid'},
        'weight_grams': 2500,
      },
      'timeline': [
        {'to_status': 'diterima', 'at': '2026-12-02T03:00:00Z'},
      ],
      'next_action': {'to_status': 'siap_diambil'},
    });
    expect(o.serviceName, 'Cuci Kering');
    expect(o.isPaid, isTrue);
    expect(o.weightLabel, '2.5Kg');
    expect(o.timeline.single.status, 'diterima');
    expect(o.resolvedNextStatus, 'siap_diambil');
  });

  test('newIdempotencyKey format and rupiah formatting', () {
    expect(
      newIdempotencyKey(),
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(rupiah(1450000), 'Rp 1.450.000');
  });
}
