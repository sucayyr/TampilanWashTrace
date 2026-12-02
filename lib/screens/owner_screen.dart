import 'package:flutter/material.dart';

import '../api/business_api.dart';
import '../api/models.dart';
import '../ui/common.dart';

/// Dashboard owner. Layout sama dengan desain upstream; angka diambil dari
/// `GET /owner/reports/daily` dan `GET /owner/reports/staff-productivity`.
class OwnerScreen extends StatelessWidget {
  const OwnerScreen({super.key, required this.api});
  final BusinessApi api;

  Future<(Json, List<Json>)> _load() async {
    final now = DateTime.now();
    final r = await Future.wait([
      api.dailyReport(day: now),
      api.staffProductivity(day: now),
    ]);
    return (r[0] as Json, r[1] as List<Json>);
  }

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
        AsyncBody<(Json, List<Json>)>(
          load: _load,
          builder: (context, data, _) {
            final (daily, staff) = data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _financeCard(daily),
                const SizedBox(height: 146),
                Text('Produktivitas Staff Operasional', style: txt(20)),
                const SizedBox(height: 30),
                if (staff.isEmpty)
                  Text('Belum ada aktivitas petugas hari ini.', style: txt(14)),
                for (var i = 0; i < staff.length; i++) ...[
                  if (i > 0) const SizedBox(height: 44),
                  _staffCard(staff[i]),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );

  static const _totalKeys = [
    'total_rupiah',
    'revenue_rupiah',
    'paid_total_rupiah',
    'total_paid_rupiah',
    'gross_rupiah',
    'income_rupiah',
  ];

  Widget _financeCard(Json daily) {
    final total = pick(daily, _totalKeys);
    return Container(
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
          Text(
            total is num ? rupiah(total.toInt()) : 'Rp -',
            style: txt(32, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _staffCard(Json s) {
    final staff = s['staff'] is Json
        ? s['staff'] as Json
        : const <String, dynamic>{};
    final name =
        pick(s, ['display_name', 'staff_name', 'name']) ??
        pick(staff, ['display_name', 'name']) ??
        'Petugas';
    final shift = [
      pick(s, ['shift']) ?? staff['shift'],
      pick(s, ['station']) ?? staff['station'],
    ].whereType<Object>().join('.');
    final count = pick(s, [
      'completed_count',
      'orders_completed',
      'order_count',
      'orders_count',
      'transitions_count',
      'transition_count',
      'total',
      'count',
    ]);
    final rate = pick(s, [
      'completion_rate',
      'completion_percent',
      'completed_percent',
    ]);
    final percent = rate is num
        ? (rate <= 1 ? rate * 100 : rate).round()
        : null;
    return Container(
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
                Text('$name', style: txt(20), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(shift.isEmpty ? '-' : shift, style: txt(14)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${count ?? '-'} ORDER', style: txt(14)),
              // Persentase hanya ditampilkan bila server mengirimnya.
              if (percent != null)
                Text('Selesai $percent%', style: txt(12, color: green)),
            ],
          ),
        ],
      ),
    );
  }
}
