import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../api/business_api.dart';
import '../api/models.dart';
import '../ui/common.dart';

/// "ANTREAN STAFF OPERASIONAL". Layout sama dengan desain upstream; data dari
/// `GET /operations/queue`, aksi `POST /orders/{id}/transitions` dan
/// `POST /orders/{id}/completion`, scan `POST /orders/resolve-qr`.
class StaffScreen extends StatefulWidget {
  const StaffScreen({
    super.key,
    required this.api,
    required this.profile,
    required this.onOpen,
  });

  final BusinessApi api;
  final Profile? profile;
  final ValueChanged<String> onOpen;

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  int _reloadKey = 0;
  final Set<String> _busy = {};

  void _reload() => setState(() => _reloadKey++);

  Future<void> _scan() async {
    // Belum ada plugin kamera: isi QR diketik/ditempel, atau dari scanner
    // barcode USB/Bluetooth yang berperilaku seperti keyboard.
    final payload = await promptText(
      context,
      title: 'Scan QR code tag baju',
      hint: 'Isi QR code',
      ok: 'Cari',
    );
    if (payload == null || payload.isEmpty || !mounted) return;
    Order? order;
    final ok = await runAction(context, () async {
      order = await widget.api.resolveQr(payload);
    });
    if (ok && order != null) widget.onOpen(order!.id);
  }

  Future<void> _advance(Order o) async {
    if (_busy.contains(o.id)) return;
    setState(() => _busy.add(o.id));
    final ready = o.status == 'siap_diambil';
    final next = o.resolvedNextStatus;
    await runAction(
      context,
      () => ready
          ? widget.api.completeOrder(o.id, expectedVersion: o.version ?? 1)
          : widget.api.transitionOrder(
              o.id,
              toStatus: next!,
              expectedVersion: o.version ?? 1,
            ),
      success: ready
          ? '${o.displayCode} selesai dan diserahkan.'
          : '${o.displayCode} → ${statusLabel(next)}',
    );
    if (!mounted) return;
    setState(() => _busy.remove(o.id));
    // Sukses atau konflik versi: muat ulang agar versi & status terbaru.
    _reload();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async => _reload(),
    child: SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(15, 18, 15, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Text('ANTREAN STAFF OPERASIONAL', style: txt(20)),
          ),
          const SizedBox(height: 8),
          Text(
            'Petugas : ${widget.profile?.displayName ?? '-'}',
            style: txt(10),
          ),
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
                onPressed: _scan,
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
          AsyncBody<PageResult<Order>>(
            key: ValueKey(_reloadKey),
            load: () => widget.api.operationsQueue(limit: 50),
            builder: (context, page, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Antrean Aktif (${page.totalActive ?? page.items.length} Cucian)',
                  style: txt(16),
                ),
                const SizedBox(height: 34),
                if (page.items.isEmpty)
                  Text('Tidak ada cucian dalam antrean.', style: txt(13)),
                for (var i = 0; i < page.items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 137),
                  _order(page.items[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _order(Order o) {
    final ready = o.status == 'siap_diambil';
    final next = o.resolvedNextStatus;
    final busy = _busy.contains(o.id);
    final action = ready
        ? 'SELESAI DAN SERAHKAN'
        : next == null
        ? statusLabel(o.status)
        : transitionLabel(next);
    final onPressed = busy || (!ready && next == null)
        ? null
        : () => _advance(o);
    return InkWell(
      onTap: () => widget.onOpen(o.id),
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
                Text(o.displayCode, style: txt(12)),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: slate,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    statusLabel(o.status),
                    style: txt(10, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(nameWithWeight(o), style: txt(12)),
            const SizedBox(height: 8),
            Text(serviceLine(o), style: txt(12)),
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
                  child: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(action, style: txt(12, color: Colors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
