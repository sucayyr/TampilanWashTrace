import 'package:flutter/material.dart';

import '../api/business_api.dart';
import '../api/errors.dart';
import '../api/models.dart';
import '../ui/common.dart';

/// "RIWAYAT CUCIAN". Layout sama dengan desain upstream.
/// Customer: `GET /history` (milik sendiri). Staff/owner: `GET /orders`.
/// Halaman berikutnya dimuat otomatis saat menggulir ke bawah.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.api,
    required this.role,
    required this.onOpen,
  });

  final BusinessApi api;
  final Role role;
  final ValueChanged<String> onOpen;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _items = <Order>[];
  String? _cursor;
  bool _loading = false;
  bool _loadedOnce = false;
  Object? _error;

  bool get _isCustomer => widget.role == Role.customer;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cursor = reset ? null : _cursor;
      final page = _isCustomer
          ? await widget.api.history(limit: 20, cursor: cursor)
          : await widget.api.orders(limit: 20, cursor: cursor);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(page.items);
        _cursor = page.nextCursor;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadedOnce = true;
        });
      }
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (_cursor != null &&
        !_loading &&
        _error == null &&
        n.metrics.extentAfter < 200) {
      _load();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: Text('RIWAYAT CUCIAN', style: txt(20)),
                ),
                const SizedBox(height: 30),
                for (final order in _items) ...[
                  _orderCard(order),
                  const SizedBox(height: 24),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(apiErrorText(_error!), style: txt(13)),
                  ),
                if (_loadedOnce && _items.isEmpty && _error == null)
                  Text('Belum ada cucian.', style: txt(13)),
                if (_loading)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                if (_isCustomer && _loadedOnce)
                  Center(child: LinkCodeButton(api: widget.api)),
              ],
            ),
          ),
        ),
      );

  Widget _orderCard(Order order) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: () => widget.onOpen(order.id),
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
                Text(order.displayCode, style: txt(12)),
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
                    statusLabel(order.status),
                    style: txt(9, color: const Color(0xFF0F172A)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(nameWithWeight(order), style: txt(12)),
            const Spacer(),
            Text(serviceLine(order), style: txt(12)),
          ],
        ),
      ),
    ),
  );
}

/// Customer menerbitkan kode penghubung akun (`POST /me/customer-link-code`)
/// untuk ditunjukkan ke kasir agar cucian tertaut ke akunnya.
class LinkCodeButton extends StatelessWidget {
  const LinkCodeButton({super.key, required this.api});
  final BusinessApi api;

  Future<void> _issue(BuildContext context) async {
    LinkCode? code;
    final ok = await runAction(context, () async {
      code = await api.customerLinkCode();
    });
    if (!ok || !context.mounted || code == null) return;
    final c = code!;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kode Penghubung Akun'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              c.code,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Tunjukkan kode ini ke kasir agar cucian tercatat di akun Anda'
              '${c.expiresAt == null ? '' : '. Berlaku sampai ${fmtDate(c.expiresAt!)} ${fmtTime(c.expiresAt!)}'}.',
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => _issue(context),
    child: Text(
      'Buat kode akun untuk kasir',
      style: txt(12, style: FontStyle.italic),
    ),
  );
}
