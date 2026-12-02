import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../api/business_api.dart';
import '../api/models.dart';
import '../ui/common.dart';
import 'history_screen.dart';
import 'label_dialog.dart';

/// "STATUS CUCIAN SAYA". Layout sama dengan desain upstream; data dari
/// `GET /orders/{id}` dan `GET /orders/{id}/notification-status`.
///
/// [orderId] null (halaman awal customer): tampilkan cucian aktif terbaru
/// dari `GET /history`.
///
/// Untuk kasir/operasional, tombol aksi ditambahkan di bawah timeline
/// (bagian atas halaman tetap sama dengan desain).
class OrderStatusScreen extends StatefulWidget {
  const OrderStatusScreen({
    super.key,
    required this.api,
    required this.role,
    required this.onBack,
    this.orderId,
  });

  final BusinessApi api;
  final Role role;
  final String? orderId;
  final VoidCallback onBack;

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen> {
  int _reloadKey = 0;

  Future<(Order?, Json?)> _load() async {
    var id = widget.orderId;
    if (id == null) {
      var page = await widget.api.history(view: 'active', limit: 1);
      if (page.items.isEmpty) {
        page = await widget.api.history(limit: 1);
      }
      if (page.items.isEmpty) return (null, null);
      id = page.items.first.id;
    }
    final results = await Future.wait<Object?>([
      widget.api.order(id),
      // Status notifikasi tidak fatal untuk halaman ini.
      widget.api
          .notificationStatus(id)
          .then<Json?>((v) => v, onError: (_) => null),
    ]);
    return (results[0] as Order, results[1] as Json?);
  }

  void _reload() => setState(() => _reloadKey++);

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async => _reload(),
    child: SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(13, 19, 13, 35),
      child: AsyncBody<(Order?, Json?)>(
        key: ValueKey('${widget.orderId}/$_reloadKey'),
        load: _load,
        builder: (context, data, _) {
          final (order, notif) = data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(order),
              if (order == null)
                _empty()
              else ...[
                const SizedBox(height: 84),
                _notificationBadge(notif, order),
                const SizedBox(height: 105),
                _summaryCard(order),
                const SizedBox(height: 20),
                ..._steps(order),
                if (widget.role == Role.cashier ||
                    widget.role == Role.operational)
                  _StaffActions(
                    api: widget.api,
                    role: widget.role,
                    order: order,
                    reload: _reload,
                  ),
              ],
            ],
          );
        },
      ),
    ),
  );

  Widget _header(Order? order) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      SizedBox(
        width: 28,
        height: 28,
        child: IconButton(
          onPressed: widget.onBack,
          padding: EdgeInsets.zero,
          color: Colors.white,
          icon: const Icon(Icons.arrow_back, size: 20),
          tooltip: 'Kembali',
        ),
      ),
      Expanded(child: Text('STATUS CUCIAN SAYA', style: txt(18))),
      Text(order?.displayCode ?? '', style: txt(12)),
    ],
  );

  Widget _empty() => Padding(
    padding: const EdgeInsets.only(top: 84),
    child: Center(
      child: Column(
        children: [
          Text(
            'Belum ada cucian yang tertaut ke akun ini.',
            textAlign: TextAlign.center,
            style: txt(15),
          ),
          const SizedBox(height: 16),
          LinkCodeButton(api: widget.api),
        ],
      ),
    ),
  );

  Widget _notificationBadge(Json? notif, Order order) {
    final optIn = notif == null
        ? order.raw['whatsapp_opt_in']
        : pick(notif, ['whatsapp_opt_in', 'opt_in', 'enabled']);
    final text = optIn == false
        ? 'Notifikasi WhatsApp Nonaktif'
        : 'Notifikasi WhatsApp Aktif';
    return Container(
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
          Text(text, style: txt(15)),
        ],
      ),
    );
  }

  Widget _summaryCard(Order order) => Container(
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
              Text(order.customerName ?? '-', style: txt(20)),
              const SizedBox(height: 8),
              Text(
                [
                  order.serviceName ?? order.serviceId,
                  order.weightLabel,
                ].where((e) => e != null && e.isNotEmpty).join('.'),
                style: txt(15),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Upstream menulis "Rp24.000" tanpa spasi.
            Text(
              rupiah(order.totalRupiah).replaceFirst(' ', ''),
              style: txt(13),
            ),
            Text(
              order.isPaid ? 'LUNAS' : 'BELUM LUNAS',
              style: txt(10, color: order.isPaid ? green : yellow),
            ),
          ],
        ),
      ],
    ),
  );

  static const _numberIcons = [
    Icons.looks_one,
    Icons.looks_two,
    Icons.looks_3,
    Icons.looks_4,
    Icons.looks_5,
    Icons.looks_6,
  ];

  /// Tahap sebelum status sekarang = selesai (centang hijau); tahap status
  /// sekarang = "Sedang Diproses" (ikon nomor, seperti desain); sisanya
  /// "Menunggu" / "Belum Selesai" untuk tahap terakhir.
  List<Widget> _steps(Order order) {
    final flow = order.workflow.isNotEmpty
        ? order.workflow.where((s) => s != 'selesai').toList()
        : orderStatuses.where((s) => s != 'selesai').toList();
    final current = flow.indexOf(order.status ?? '');
    final allDone = order.isFinal || order.status == flow.lastOrNull;
    return [
      for (var i = 0; i < flow.length; i++)
        () {
          final entry = order.timeline
              .where((t) => t.status == flow[i])
              .lastOrNull;
          final done = allDone || (current >= 0 && i < current);
          final active = !allDone && i == current;
          final note = done
              ? [
                  if (entry?.at != null) '${fmtTime(entry!.at!)} WIB',
                  entry?.note ?? entry?.actor,
                ].whereType<String>().join('.')
              : active
              ? 'Sedang Diproses'
              : i == flow.length - 1
              ? 'Belum Selesai'
              : 'Menunggu';
          return _step(
            done
                ? Icons.check_circle
                : active
                ? _numberIcons[i.clamp(0, _numberIcons.length - 1)]
                : Icons.circle_outlined,
            statusStepTitle(flow[i]),
            note.isEmpty ? 'Selesai' : note,
            done,
          );
        }(),
    ];
  }

  Widget _step(IconData icon, String title, String note, bool done) => SizedBox(
    height: 86,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 56,
          child: Icon(
            icon,
            color: done ? green : const Color(0xFFB4C0D2),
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

/// Aksi petugas di bawah timeline: transisi status (operasional), selesai &
/// serahkan, pelunasan, tautkan akun, cetak label (kasir).
class _StaffActions extends StatelessWidget {
  const _StaffActions({
    required this.api,
    required this.role,
    required this.order,
    required this.reload,
  });

  final BusinessApi api;
  final Role role;
  final Order order;
  final VoidCallback reload;

  int get _version => order.version ?? 1;
  bool get _cashier => role == Role.cashier;
  bool get _operational => role == Role.operational;

  @override
  Widget build(BuildContext context) {
    final next = order.resolvedNextStatus;
    final ready = order.status == 'siap_diambil';
    final buttons = <Widget>[
      if (_operational && !order.isFinal && !ready && next != null)
        primaryButton(transitionLabel(next), () async {
          final ok = await runAction(
            context,
            () => api.transitionOrder(
              order.id,
              toStatus: next,
              expectedVersion: _version,
            ),
            success: 'Status diubah ke ${statusLabel(next)}.',
          );
          if (ok) reload();
        }, color: blue),
      if ((_cashier || _operational) && ready)
        primaryButton('SELESAI DAN SERAHKAN', () async {
          final ok = await runAction(
            context,
            () => api.completeOrder(order.id, expectedVersion: _version),
            success: 'Pesanan selesai dan diserahkan.',
          );
          if (ok) reload();
        }, color: blue),
      if (_cashier && !order.isPaid && !order.isFinal)
        primaryButton('CATAT PELUNASAN', () => _payment(context), color: blue),
      if (_cashier && !order.isFinal)
        primaryButton(
          'TAUTKAN AKUN PELANGGAN',
          () => _link(context),
          color: blue,
        ),
      if (_cashier)
        primaryButton(
          'CETAK QR CODE TAG',
          () => showLabelDialog(context, api, order.id),
          color: blue,
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(
        child: Column(
          children: [
            for (final b in buttons) ...[b, const SizedBox(height: 12)],
          ],
        ),
      ),
    );
  }

  Future<void> _payment(BuildContext context) async {
    final total = order.totalRupiah ?? 0;
    final method = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Pelunasan ${rupiah(total)}'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'cash'),
            child: const Text('Tunai (cash)'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'manual_transfer'),
            child: const Text('Transfer manual'),
          ),
        ],
      ),
    );
    if (method == null || !context.mounted) return;
    String? reference;
    if (method == 'manual_transfer') {
      reference = await promptText(
        context,
        title: 'Referensi transfer (opsional)',
        hint: 'No. referensi / nama pengirim',
      );
      if (reference == null || !context.mounted) return;
    }
    final ok = await runAction(
      context,
      () => api.payment(
        order.id,
        amountRupiah: total,
        method: method,
        reference: reference,
        expectedVersion: _version,
      ),
      success: 'Pelunasan tercatat.',
    );
    if (ok) reload();
  }

  Future<void> _link(BuildContext context) async {
    final code = await promptText(
      context,
      title: 'Kode penghubung akun',
      hint: 'Kode dari aplikasi pelanggan',
      ok: 'Tautkan',
    );
    if (code == null || code.isEmpty || !context.mounted) return;
    final ok = await runAction(
      context,
      () => api.customerLink(order.id, code: code, expectedVersion: _version),
      success: 'Pesanan tertaut ke akun pelanggan.',
    );
    if (ok) reload();
  }
}
