import 'package:flutter/material.dart';

import '../api/errors.dart';
import '../api/models.dart';

// Warna dan gaya teks sama persis dengan desain upstream (lib/main.dart).
const navy = Color(0xCC0F172A);
const blue = Color(0xCC2563EB);
const card = Color(0xCC334155);
const slate = Color(0xFF596F8F);
const white = Color(0xFFF1F5F9);
const green = Color(0xFF33E373);
const yellow = Color(0xFFDDC946);

/// Indeks halaman, sama dengan IndexedStack upstream.
abstract final class Pages {
  static const unavailable = 0;
  static const owner = 1;
  static const history = 2;
  static const status = 3;
  static const staff = 4;
  static const cashier = 5;
}

int homePageFor(Role role) => switch (role) {
  Role.owner => Pages.owner,
  Role.customer => Pages.status,
  Role.operational => Pages.staff,
  Role.cashier => Pages.cashier,
  Role.unknown => Pages.unavailable,
};

TextStyle txt(
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.normal,
  FontStyle style = FontStyle.normal,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  fontStyle: style,
  height: 1.15,
);

String two(int v) => v.toString().padLeft(2, '0');
String fmtDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';
String fmtTime(DateTime d) => '${two(d.hour)}.${two(d.minute)}';

/// "Gissele (3Kg)" seperti kartu upstream.
String nameWithWeight(Order o) =>
    '${o.customerName ?? '-'}'
    '${o.weightLabel.isEmpty ? '' : ' (${o.weightLabel})'}';

String serviceLine(Order o) =>
    'Layanan : ${o.serviceName ?? o.serviceId ?? '-'}';

/// Label tombol aksi kartu antrean, gaya upstream "Ubah → DiSetrika".
String transitionLabel(String next) => switch (next) {
  'dicuci' => 'Ubah → DiCuci',
  'dikeringkan' => 'Ubah → DiKeringkan',
  'disetrika' => 'Ubah → DiSetrika',
  'siap_diambil' => 'Ubah → Siap Diambil',
  _ => 'Ubah → ${statusLabel(next)}',
};

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Jalankan aksi API, tampilkan error di snackbar. True bila sukses.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) toast(context, success);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, apiErrorText(e));
    return false;
  }
}

/// Memuat data async dengan spinner, pesan error, dan tombol coba lagi.
class AsyncBody<T> extends StatefulWidget {
  const AsyncBody({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload)
  builder;

  @override
  State<AsyncBody<T>> createState() => _AsyncBodyState<T>();
}

class _AsyncBodyState<T> extends State<AsyncBody<T>> {
  late Future<T> _future = widget.load();

  void _reload() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator(color: Colors.white)),
        );
      }
      if (snap.hasError) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              children: [
                Text(
                  apiErrorText(snap.error!),
                  textAlign: TextAlign.center,
                  style: txt(13),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: blue),
                  onPressed: _reload,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        );
      }
      return widget.builder(context, snap.data as T, _reload);
    },
  );
}

Widget primaryButton(
  String label,
  VoidCallback? onPressed, {
  double width = 281,
  double height = 38,
  double fontSize = 14,
  Color color = const Color(0xFF2563EB),
}) => SizedBox(
  width: width,
  height: height,
  child: FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: color,
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    onPressed: onPressed,
    child: Text(label, style: txt(fontSize, color: white)),
  ),
);

/// Dialog input teks sederhana. Null bila dibatalkan.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? hint,
  String? initial,
  TextInputType? keyboardType,
  String ok = 'OK',
}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.black45),
          fillColor: const Color(0x11000000),
        ),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, c.text.trim()),
          child: Text(ok),
        ),
      ],
    ),
  );
}
