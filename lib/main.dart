import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'dart:math' as math;

void main() => runApp(const WashTraceApp());

const navy = Color(0xCC0F172A);
const blue = Color(0xCC2563EB);
const card = Color(0xCC334155);
const slate = Color(0xFF596F8F);
const white = Color(0xFFF1F5F9);

class WashTraceApp extends StatefulWidget {
  const WashTraceApp({super.key});
  @override
  State<WashTraceApp> createState() => _WashTraceAppState();
}

class _WashTraceAppState extends State<WashTraceApp> {
  int page = 0;
  final List<int> _routeHistory = [];

  void go(int value) => setState(() {
    if (value != page) _routeHistory.add(page);
    page = value;
  });

  void back() => setState(() {
    page = _routeHistory.isEmpty ? 0 : _routeHistory.removeLast();
  });

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'WashTrace',
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0x66334155),
        hintStyle: TextStyle(color: Color(0x99FFFFFF), fontSize: 14),
        contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        border: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
      ),
    ),
    home: ScreenShell(
      current: page,
      onBack: back,
      child: IndexedStack(
        index: page,
        children: [
          LoginScreen(onGo: go),
          OwnerScreen(),
          CustomerHistoryScreen(onGo: go),
          CustomerScreen(onBack: back),
          StaffScreen(onGo: go),
          CashierScreen(onGo: go),
        ],
      ),
    ),
  );
}

class ScreenShell extends StatelessWidget {
  const ScreenShell({
    super.key,
    required this.child,
    required this.current,
    required this.onBack,
  });
  final Widget child;
  final int current;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = math.min(constraints.maxWidth / 412, 1.0);
          return Center(
            child: SingleChildScrollView(
              child: SizedBox(
                width: 412 * scale,
                height: 917 * scale,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: 412,
                    height: 917,
                    child: Stack(
                      children: [
                        Positioned.fill(child: child),
                        if (current != 0 && current != 3)
                          Positioned(
                            left: 6,
                            top: 6,
                            child: IconButton(
                              onPressed: onBack,
                              color: Colors.white,
                              icon: const Icon(Icons.arrow_back),
                              tooltip: 'Kembali',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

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

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.onGo});
  final ValueChanged<int> onGo;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SizedBox(
      height: 917,
      child: Stack(
        children: [
          const Positioned(
            top: 57,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'WashTrace',
                style: TextStyle(fontSize: 24, color: Colors.white),
              ),
            ),
          ),
          const Positioned(
            top: 91,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'Sistem Tracking laundry real-time',
                style: TextStyle(fontSize: 13, color: Colors.white),
              ),
            ),
          ),
          Positioned(
            top: 303,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'Login Customer',
                style: txt(13, color: Colors.white, style: FontStyle.italic),
              ),
            ),
          ),
          Positioned(
            top: 335,
            left: 45,
            child: SizedBox(
              width: 342,
              height: 32,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFD9D9D9),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  children: [
                    Text(
                      'No.Handphone :',
                      style: txt(11, color: Colors.black87),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: TextField(
                        style: txt(11, color: Colors.black87),
                        decoration: const InputDecoration(
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 386,
            left: 45,
            child: SizedBox(
              width: 342,
              height: 32,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFD9D9D9),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  children: [
                    Text('Password :', style: txt(11, color: Colors.black87)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: TextField(
                        obscureText: true,
                        style: txt(11, color: Colors.black87),
                        decoration: const InputDecoration(
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 426,
            right: 68,
            child: TextButton(
              onPressed: () {},
              child: Text('Lupa Password?', style: txt(10)),
            ),
          ),
          Positioned(
            top: 474,
            left: 69,
            child: SizedBox(
              width: 281,
              height: 40,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                onPressed: () => onGo(2),
                child: Text('MASUK SEKARANG', style: txt(16, color: white)),
              ),
            ),
          ),
          Positioned(
            top: 522,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'Belum punya akun? Daftar disini',
                style: txt(12, color: white, style: FontStyle.italic),
              ),
            ),
          ),
          Positioned(
            top: 837,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'Akses staff dan owner :',
                style: txt(14, color: white, style: FontStyle.italic),
              ),
            ),
          ),
          Positioned(
            top: 871,
            left: 117,
            child: _quick('Staff Kasir', () => onGo(5)),
          ),
          Positioned(
            top: 871,
            left: 219,
            child: _quick('Owner', () => onGo(1)),
          ),
        ],
      ),
    ),
  );

  Widget _quick(String label, VoidCallback tap) => SizedBox(
    width: 75,
    height: 24,
    child: FilledButton(
      style: FilledButton.styleFrom(
        padding: EdgeInsets.zero,
        backgroundColor: const Color(0xFF2563EB),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      onPressed: tap,
      child: Text(label, style: txt(10)),
    ),
  );
}

class OwnerScreen extends StatelessWidget {
  const OwnerScreen({super.key});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Text('DASHBOARD OWNER WASHTRACE', style: txt(20)),
        ),
        const SizedBox(height: 7),
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Text('Laporan Ekskutif Hari Ini', style: txt(15)),
        ),
        const SizedBox(height: 73),
        Container(
          width: double.infinity,
          height: 145,
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('RINGKASAN KEUANGAN HARI INI', style: txt(15)),
              const Spacer(),
              Text('Rp 1.450.000', style: txt(32, weight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: 146),
        Text('Produktivitas Staff Operasional', style: txt(20)),
        const SizedBox(height: 30),
        _staffCard('Staff Angel', 'Shift Pagi.Operational', '17 ORDER'),
        const SizedBox(height: 44),
        _staffCard('Staff Kevin', 'Shift Siang.Finishing', '20 ORDER'),
      ],
    ),
  );

  Widget _staffCard(String name, String shift, String orders) => Container(
    height: 78,
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
    decoration: BoxDecoration(
      color: slate,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: txt(20)),
              const SizedBox(height: 3),
              Text(shift, style: txt(14)),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(orders, style: txt(14)),
            Text(
              'Selesai 100%',
              style: txt(12, color: const Color(0xFF33E373)),
            ),
          ],
        ),
      ],
    ),
  );
}

class CustomerHistoryScreen extends StatelessWidget {
  const CustomerHistoryScreen({super.key, required this.onGo});
  final ValueChanged<int> onGo;

  static const orders = [
    ('#ORD-8821', 'Gissele (3Kg)', 'DIKERINGKAN', 'Layanan : Cuci Setrika'),
    ('#ORD-8822', 'Lupi (4Kg)', 'SIAP DIAMBIL', 'Layanan : Cuci Kering'),
    ('#ORD-8823', 'Ory (5Kg)', 'DIKERINGKAN', 'Layanan : Cuci Setrika'),
    ('#ORD-8824', 'Ajeng (2Kg)', 'SIAP DIAMBIL', 'Layanan : Cuci Kering'),
    ('#ORD-8825', 'Vio (3Kg)', 'DIKERINGKAN', 'Layanan : Cuci Setrika'),
  ];

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Text('RIWAYAT CUCIAN', style: txt(20)),
        ),
        const SizedBox(height: 30),
        for (final order in orders) ...[
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onGo(3),
              borderRadius: BorderRadius.circular(5),
              child: Container(
                width: double.infinity,
                height: 98,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: card.withValues(alpha: .8),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(order.$1, style: txt(12)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: slate,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            order.$3,
                            style: txt(9, color: const Color(0xFF0F172A)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(order.$2, style: txt(12)),
                    const Spacer(),
                    Text(order.$4, style: txt(12)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ],
    ),
  );
}

class CustomerScreen extends StatelessWidget {
  const CustomerScreen({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(13, 19, 13, 35),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: IconButton(
                onPressed: onBack,
                padding: EdgeInsets.zero,
                color: Colors.white,
                icon: const Icon(Icons.arrow_back, size: 20),
                tooltip: 'Kembali',
              ),
            ),
            Expanded(child: Text('STATUS CUCIAN SAYA', style: txt(18))),
            Text('#ORD-8821', style: txt(12)),
          ],
        ),
        const SizedBox(height: 84),
        Container(
          height: 33,
          decoration: BoxDecoration(
            color: slate,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                'assets/figma/customer_vector_1.svg',
                width: 15,
                height: 19,
              ),
              const SizedBox(width: 10),
              Text('Notifikasi WhatsApp Aktif', style: txt(15)),
            ],
          ),
        ),
        const SizedBox(height: 105),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: card.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: slate,
                child: Icon(Icons.person, color: Colors.white),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Gissele', style: txt(20)),
                    const SizedBox(height: 8),
                    Text('Cuci Setrika.3Kg', style: txt(15)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Rp24.000', style: txt(13)),
                  Text(
                    'BELUM LUNAS',
                    style: txt(10, color: const Color(0xFFDDC946)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _step(
          Icons.check_circle,
          'Diterima Kasir',
          '10.00 WIB.cucian telah ditimbang',
          true,
        ),
        _step(Icons.check_circle, 'Proses Dicuci', '10.30 Mesin cuci', true),
        _step(Icons.looks_3, 'Proses Dikeringkan', 'Sedang Diproses', false),
        _step(Icons.circle_outlined, 'Disetrika Dan Rapih', 'Menunggu', false),
        _step(Icons.circle_outlined, 'Siap Diambil', 'Belum Selesai', false),
      ],
    ),
  );

  Widget _step(IconData icon, String title, String note, bool done) => SizedBox(
    height: 86,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 56,
          child: Icon(
            icon,
            color: done ? const Color(0xFF33E373) : const Color(0xFFB4C0D2),
            size: 27,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: txt(
                12,
                color: done ? Colors.white : const Color(0xFFD9D9D9),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              note,
              style: txt(
                10,
                color: done ? Colors.white70 : const Color(0xFFB4B16B),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key, required this.onGo});
  final ValueChanged<int> onGo;

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  String _firstStatus = 'DIKERINGKAN';
  bool _secondOrderVisible = true;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(15, 18, 15, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Text('ANTREAN STAFF OPERASIONAL', style: txt(20)),
        ),
        const SizedBox(height: 8),
        Text('Petugas : Dewi', style: txt(10)),
        const SizedBox(height: 62),
        Center(
          child: SizedBox(
            width: 274,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text('Membuka kamera...')),
                  );
              },
              icon: SvgPicture.asset(
                'assets/figma/staff_scanner.svg',
                width: 24,
                height: 24,
              ),
              label: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('SCAN QR CODE TAG BAJU', style: txt(13)),
                  Text('Arahkan kamera ke QR tag baju', style: txt(9)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 30),
        Text(
          'Antrean Aktif (${_secondOrderVisible ? 2 : 1} Cucian)',
          style: txt(16),
        ),
        const SizedBox(height: 34),
        _order(
          '#ORD-8821',
          'Gissele (3Kg)',
          _firstStatus,
          'Layanan : Cuci Setrika',
          _firstStatus == 'DIKERINGKAN'
              ? 'Ubah \u2192 DiSetrika'
              : 'SEDANG DISETRIKA',
          onPressed: _firstStatus == 'DIKERINGKAN'
              ? () => setState(() => _firstStatus = 'DISETRIKA')
              : null,
        ),
        if (_secondOrderVisible) ...[
          const SizedBox(height: 137),
          _order(
            '#ORD-8822',
            'Lupi (4Kg)',
            'SIAP DIAMBIL',
            'Layanan : Cuci Kering',
            'SELESAI DAN SERAHKAN',
            onPressed: () => setState(() => _secondOrderVisible = false),
          ),
        ],
      ],
    ),
  );

  Widget _order(
    String id,
    String name,
    String status,
    String service,
    String action, {
    required VoidCallback? onPressed,
  }) => InkWell(
    onTap: () => widget.onGo(3),
    borderRadius: BorderRadius.circular(5),
    child: Container(
      height: 149,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: card.withValues(alpha: .8),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(id, style: txt(12)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: slate,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(status, style: txt(10, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(name, style: txt(12)),
          const SizedBox(height: 8),
          Text(service, style: txt(12)),
          const Spacer(),
          Center(
            child: SizedBox(
              height: 30,
              width: 179,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                onPressed: onPressed,
                child: Text(action, style: txt(12, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class CashierScreen extends StatefulWidget {
  const CashierScreen({super.key, required this.onGo});
  final ValueChanged<int> onGo;
  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  String service = 'Cuci Kering';
  String type = 'Satuan';
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(17, 19, 17, 30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Text('WashTrace Kasir', style: txt(20)),
        ),
        const SizedBox(height: 45),
        Row(
          children: [
            SvgPicture.asset(
              'assets/figma/cashier_order.svg',
              width: 19,
              height: 19,
            ),
            const SizedBox(width: 5),
            Text('Buat Pesanan Baru :', style: txt(16)),
          ],
        ),
        const SizedBox(height: 8),
        Text('Masukan detail lengkap cucian pelanggan', style: txt(12)),
        const SizedBox(height: 26),
        Text('Catatan Khusus :', style: txt(12, style: FontStyle.italic)),
        const SizedBox(height: 5),
        SizedBox(
          height: 22,
          child: TextField(
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(hintText: 'Noda saus di kerah'),
          ),
        ),
        const SizedBox(height: 30),
        _label('Nama Pelanggan'),
        const SizedBox(height: 8),
        const TextField(
          style: TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: 'Nama pelanggan'),
        ),
        const SizedBox(height: 22),
        _label('Nomor WhatsApp'),
        const SizedBox(height: 8),
        const TextField(
          style: TextStyle(color: Colors.white),
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(hintText: '085-xxxx-xx'),
        ),
        const SizedBox(height: 22),
        _label('Berat Pakaian'),
        const SizedBox(height: 8),
        Row(
          children: const [
            Expanded(
              child: TextField(
                style: TextStyle(color: Colors.white),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(hintText: '20'),
              ),
            ),
            SizedBox(width: 8),
            SizedBox(
              width: 42,
              child: Center(
                child: Text('Kg', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        _label('Kategori Layanan'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 20,
          runSpacing: 20,
          children: [
            _pill(
              'Cuci Kering',
              service == 'Cuci Kering',
              () => setState(() => service = 'Cuci Kering'),
            ),
            _pill(
              'Cuci Setrika',
              service == 'Cuci Setrika',
              () => setState(() => service = 'Cuci Setrika'),
            ),
            _pill(
              'Satuan',
              type == 'Satuan',
              () => setState(() => type = 'Satuan'),
            ),
            _pill(
              'Karpet',
              type == 'Karpet',
              () => setState(() => type = 'Karpet'),
            ),
          ],
        ),
        const SizedBox(height: 28),
        _label('Estimasi Selesai'),
        const SizedBox(height: 8),
        Row(
          children: [
            _dateBox('13/11/2026', 121),
            const SizedBox(width: 41),
            _dateBox('04:00 PM', 74),
          ],
        ),
        const SizedBox(height: 40),
        Center(
          child: SizedBox(
            width: 281,
            height: 38,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Pesanan dibuat'),
                  content: const Text('QR code tag siap dicetak.'),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onGo(4);
                      },
                      child: const Text('OK'),
                    ),
                  ],
                ),
              ),
              child: Text('CETAK QR CODE TAG', style: txt(14)),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _label(String text) => Text(text, style: txt(15));
  Widget _pill(String label, bool active, VoidCallback tap) => SizedBox(
    width: 150,
    height: 38,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: active ? const Color(0xFF2563EB) : card,
        shape: const StadiumBorder(),
      ),
      onPressed: tap,
      child: Text(label, style: txt(14)),
    ),
  );
  Widget _dateBox(String value, double width) => Container(
    width: width,
    height: 28,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(value, style: txt(12)),
  );
}
