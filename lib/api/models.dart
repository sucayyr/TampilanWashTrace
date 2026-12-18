// Model WashTrace API. Skema `Me`, `Service`, `OrderStatus`, `Role` berasal
// dari openapi.json. Banyak response lain hanya bertipe `object` di spec, jadi
// parser di bawah toleran terhadap beberapa nama field dan menyimpan [raw].

typedef Json = Map<String, dynamic>;

enum Role { customer, cashier, operational, owner, unknown }

Role roleFrom(String? v) => switch (v) {
  'customer' => Role.customer,
  'cashier' => Role.cashier,
  'operational' => Role.operational,
  'owner' => Role.owner,
  _ => Role.unknown,
};

/// Urutan status sesuai enum `OrderStatus` di spec.
const orderStatuses = [
  'diterima',
  'dicuci',
  'dikeringkan',
  'disetrika',
  'siap_diambil',
  'selesai',
];

String statusLabel(String? s) => switch (s) {
  'diterima' => 'DITERIMA',
  'dicuci' => 'DICUCI',
  'dikeringkan' => 'DIKERINGKAN',
  'disetrika' => 'DISETRIKA',
  'siap_diambil' => 'SIAP DIAMBIL',
  'selesai' => 'SELESAI',
  null => '-',
  _ => s.toUpperCase().replaceAll('_', ' '),
};

String statusStepTitle(String s) => switch (s) {
  'diterima' => 'Diterima Kasir',
  'dicuci' => 'Proses Dicuci',
  'dikeringkan' => 'Proses Dikeringkan',
  'disetrika' => 'Disetrika Dan Rapih',
  'siap_diambil' => 'Siap Diambil',
  'selesai' => 'Selesai Diserahkan',
  _ => statusLabel(s),
};

String? _str(dynamic v) => v?.toString();
int? _int(dynamic v) => v is int
    ? v
    : v is num
    ? v.toInt()
    : int.tryParse('${v ?? ''}');
DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
Json? _map(dynamic v) => v is Map<String, dynamic> ? v : null;
List<dynamic> _list(dynamic v) => v is List ? v : const [];

/// Ambil nilai pertama yang tidak null dari beberapa kandidat key.
dynamic pick(Json j, List<String> keys) {
  for (final k in keys) {
    if (j[k] != null) return j[k];
  }
  return null;
}

class Profile {
  const Profile({
    required this.id,
    required this.role,
    required this.raw,
    this.authUserId,
    this.displayName,
    this.status,
    this.shift,
    this.station,
    this.contactPhone,
    this.capabilities = const [],
  });

  final String id;
  final String? authUserId;
  final String? displayName;
  final Role role;
  final String? status;
  final String? shift;
  final String? station;
  final String? contactPhone;
  final List<String> capabilities;
  final Json raw;

  factory Profile.fromJson(Json j) => Profile(
    id: _str(j['id']) ?? '',
    authUserId: _str(j['auth_user_id']),
    displayName: _str(j['display_name']),
    role: roleFrom(_str(j['role'])),
    status: _str(j['status']),
    shift: _str(j['shift']),
    station: _str(j['station']),
    contactPhone: _str(j['contact_phone']),
    capabilities: _list(j['capabilities']).map((e) => '$e').toList(),
    raw: j,
  );
}

class Service {
  const Service({
    required this.id,
    required this.name,
    required this.workflow,
    this.requiresWeight = true,
    this.configVersion,
    this.pricePerKg,
  });

  final String id;
  final String name;
  final bool requiresWeight;
  final int? configVersion;
  final int? pricePerKg;
  final List<String> workflow;

  factory Service.fromJson(Json j) => Service(
    id: _str(j['id']) ?? '',
    name: _str(j['name']) ?? _str(j['id']) ?? '-',
    requiresWeight: j['requires_weight'] as bool? ?? true,
    configVersion: _int(j['config_version']),
    pricePerKg: _int(j['price_per_kg'] ?? j['price_per_kg_rupiah']),
    workflow: _list(j['workflow']).map((e) => '$e').toList(),
  );
}

class TimelineEntry {
  const TimelineEntry({
    required this.status,
    required this.raw,
    this.at,
    this.actor,
    this.note,
  });

  final String? status;
  final DateTime? at;
  final String? actor;
  final String? note;
  final Json raw;

  factory TimelineEntry.fromJson(Json j) {
    final actor = pick(j, ['actor_name', 'actor', 'by', 'performed_by']);
    return TimelineEntry(
      status: _str(pick(j, ['to_status', 'status', 'event', 'type'])),
      at: _date(pick(j, ['at', 'occurred_at', 'created_at', 'timestamp'])),
      actor: actor is Map
          ? _str(actor['display_name'] ?? actor['name'])
          : _str(actor),
      note: _str(j['note']),
      raw: j,
    );
  }
}

class Order {
  const Order({
    required this.id,
    required this.raw,
    this.code,
    this.customerName,
    this.whatsappNumber,
    this.weightGrams,
    this.serviceId,
    this.serviceName,
    this.status,
    this.version,
    this.totalRupiah,
    this.paymentStatus,
    this.notes,
    this.estimatedReadyAt,
    this.createdAt,
    this.workflow = const [],
    this.timeline = const [],
    this.nextStatus,
    this.nextActionLabel,
  });

  final String id;
  final String? code;
  final String? customerName;
  final String? whatsappNumber;
  final int? weightGrams;
  final String? serviceId;
  final String? serviceName;
  final String? status;
  final int? version;
  final int? totalRupiah;
  final String? paymentStatus;
  final String? notes;
  final DateTime? estimatedReadyAt;
  final DateTime? createdAt;
  final List<String> workflow;
  final List<TimelineEntry> timeline;

  /// Status tujuan berikutnya dari `next_action` (bila server mengirimnya).
  final String? nextStatus;
  final String? nextActionLabel;
  final Json raw;

  bool get isPaid {
    final p = paymentStatus?.toLowerCase();
    return p == 'paid' || p == 'lunas' || p == 'settled';
  }

  bool get isFinal => status == 'selesai';

  String get displayCode =>
      code ?? '#${id.length > 8 ? id.substring(0, 8).toUpperCase() : id}';

  String get weightLabel {
    final g = weightGrams;
    if (g == null) return '';
    final kg = g / 1000;
    return '${kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(1)}Kg';
  }

  /// Status berikutnya: pakai `next_action` dari server, lalu workflow
  /// layanan, terakhir urutan default.
  String? get resolvedNextStatus {
    if (nextStatus != null) return nextStatus;
    final flow = workflow.isNotEmpty ? workflow : orderStatuses;
    final i = flow.indexOf(status ?? '');
    if (i < 0 || i + 1 >= flow.length) return null;
    return flow[i + 1];
  }

  factory Order.fromJson(Json input) {
    // Detail bisa berbentuk { order: {...}, timeline: [...], next_action: ... }.
    final inner = _map(input['order']);
    final j = inner == null ? input : {...inner, ...input}
      ..remove('order');

    final service = _map(j['service']);
    final customer = _map(j['customer']);
    final payment = _map(j['payment']);
    final next = j['next_action'];
    final nextMap = _map(next);

    String? payStatus = _str(pick(j, ['payment_status']) ?? payment?['status']);
    if (payStatus == null) {
      if (j['paid_at'] != null || payment?['paid_at'] != null) {
        payStatus = 'paid';
      } else if (j['is_paid'] is bool) {
        payStatus = (j['is_paid'] as bool) ? 'paid' : 'unpaid';
      }
    }

    return Order(
      id: _str(pick(j, ['id', 'order_id'])) ?? '',
      code: _str(
        pick(j, [
          'order_code',
          'code',
          'order_number',
          'public_code',
          'number',
        ]),
      ),
      customerName: _str(j['customer_name'] ?? customer?['name']),
      whatsappNumber: _str(
        j['whatsapp_number'] ?? customer?['whatsapp_number'],
      ),
      weightGrams: _int(j['weight_grams']),
      serviceId: _str(j['service_id'] ?? service?['id']),
      serviceName: _str(j['service_name'] ?? service?['name']),
      status: _str(j['status']),
      version: _int(pick(j, ['version', 'row_version'])),
      totalRupiah: _int(j['total_rupiah']),
      paymentStatus: payStatus,
      notes: _str(j['notes']),
      estimatedReadyAt: _date(j['estimated_ready_at']),
      createdAt: _date(pick(j, ['created_at', 'received_at'])),
      workflow: _list(j['workflow'] ?? service?['workflow'])
          .map((e) => '$e')
          .toList(),
      timeline: _list(j['timeline'])
          .whereType<Json>()
          .map(TimelineEntry.fromJson)
          .toList(),
      nextStatus:
          _str(nextMap?['to_status'] ?? nextMap?['status']) ??
          (next is String && orderStatuses.contains(next) ? next : null),
      nextActionLabel:
          _str(nextMap?['label'] ?? nextMap?['action']) ??
          (next is String ? next : null),
      raw: j,
    );
  }
}

/// Hasil daftar ber-cursor (`limit` + `cursor`).
class PageResult<T> {
  const PageResult({
    required this.items,
    this.nextCursor,
    this.meta = const {},
  });

  final List<T> items;
  final String? nextCursor;
  final Json meta;

  int? get totalActive => _int(meta['total_active']);
}

class LinkCode {
  const LinkCode({required this.code, this.expiresAt});
  final String code;
  final DateTime? expiresAt;

  factory LinkCode.fromJson(Json j) => LinkCode(
    code: _str(j['link_code']) ?? '',
    expiresAt: _date(j['expires_at']),
  );
}

/// Input `POST /orders`.
class NewOrder {
  const NewOrder({
    required this.customerName,
    required this.whatsappNumber,
    required this.whatsappOptIn,
    required this.weightGrams,
    required this.serviceId,
    required this.estimatedReadyAt,
    required this.totalRupiah,
    this.notes,
    this.pricingNote,
    this.customerLinkCode,
  });

  final String customerName;
  final String whatsappNumber;
  final bool whatsappOptIn;
  final int weightGrams;
  final String serviceId;
  final DateTime estimatedReadyAt;
  final int totalRupiah;
  final String? notes;
  final String? pricingNote;
  final String? customerLinkCode;

  Json toJson() => {
    'customer_name': customerName,
    'whatsapp_number': whatsappNumber,
    'whatsapp_opt_in': whatsappOptIn,
    'weight_grams': weightGrams,
    'service_id': serviceId,
    'estimated_ready_at': estimatedReadyAt.toUtc().toIso8601String(),
    'total_rupiah': totalRupiah,
    if (notes != null && notes!.isNotEmpty) 'notes': notes,
    if (pricingNote != null && pricingNote!.isNotEmpty)
      'pricing_note': pricingNote,
    if (customerLinkCode != null && customerLinkCode!.isNotEmpty)
      'customer_link_code': customerLinkCode,
  };
}

String rupiah(int? v) {
  if (v == null) return 'Rp -';
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return 'Rp ${v < 0 ? '-' : ''}$b';
}
