// Isi pesanan contoh ke server WashTrace lewat `POST /orders` (akun kasir).
// Dipanggil dari tombol yang hanya muncul di build debug (lihat
// CashierScreen). Pesanan baru berstatus `diterima`; staff operasional
// memprosesnya dari antrean.

import '../api/business_api.dart';
import '../api/models.dart';

/// Data contoh, sama dengan contoh di desain upstream.
const _samples = [
  ('Gissele', 3000, 'setrika'),
  ('Lupi', 4000, 'kering'),
  ('Ory', 5000, 'setrika'),
  ('Ajeng', 2000, 'kering'),
  ('Vio', 3000, 'setrika'),
];

const dummySeedCount = 5;
const dummyNote = 'DATA DUMMY - boleh dihapus';
const _pricePerKg = 8000;

// Satu key per pesanan contoh selama app berjalan: tombol ditekan dua kali
// atau dicoba ulang setelah error jaringan tidak membuat pesanan ganda
// (selama server masih menyimpan key idempotensi tersebut).
final _keys = List.generate(_samples.length, (_) => newIdempotencyKey());

/// Buat pesanan contoh satu per satu. [onProgress] dipanggil setelah tiap
/// pesanan berhasil. Berhenti dan melempar error pada kegagalan pertama.
Future<List<Order>> seedDummyOrders(
  BusinessApi api, {
  void Function(int done, int total)? onProgress,
}) async {
  final services = await api.services();
  if (services.isEmpty) {
    throw StateError('Server tidak punya layanan aktif.');
  }
  Service serviceFor(String hint) => services.firstWhere(
    (s) => s.name.toLowerCase().contains(hint) || s.id.contains(hint),
    orElse: () => services.first,
  );

  final now = DateTime.now();
  final created = <Order>[];
  for (var i = 0; i < _samples.length; i++) {
    final (name, grams, hint) = _samples[i];
    final order = await api.createOrder(
      NewOrder(
        customerName: name,
        // Nomor fiktif dan tanpa persetujuan WhatsApp agar tidak ada pesan
        // terkirim ke nomor sungguhan.
        whatsappNumber: '0800000000${i + 1}',
        whatsappOptIn: false,
        weightGrams: grams,
        serviceId: serviceFor(hint).id,
        estimatedReadyAt: now.add(Duration(hours: 24 + i * 2)),
        totalRupiah: grams * _pricePerKg ~/ 1000,
        notes: dummyNote,
      ),
      idempotencyKey: _keys[i],
    );
    created.add(order);
    onProgress?.call(i + 1, _samples.length);
  }
  return created;
}
