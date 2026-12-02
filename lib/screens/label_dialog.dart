import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api/models.dart';
import '../api/business_api.dart';
import '../ui/common.dart';

/// Tampilkan label QR (`GET /orders/{id}/label`) lalu catat hasil cetak
/// (`POST /orders/{id}/print-events`). Pencetakan fisik ke printer belum
/// diintegrasikan; kasir mengonfirmasi hasilnya manual.
Future<void> showLabelDialog(
  BuildContext context,
  BusinessApi api,
  String orderId,
) => showDialog<void>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: const Text('Label QR Pesanan'),
    content: SizedBox(
      width: 280,
      child: AsyncBody<Json>(
        load: () => api.label(orderId),
        builder: (context, label, _) {
          final payload = pick(label, [
            'qr_payload',
            'qr',
            'payload',
            'qr_data',
            'qr_value',
          ])?.toString();
          final info = label.entries
              .where((e) => e.value is String || e.value is num)
              .where((e) => !e.key.startsWith('qr'))
              .toList();
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (payload != null)
                QrImageView(data: payload, size: 200)
              else
                const Text('Payload QR tidak ditemukan di respons label.'),
              const SizedBox(height: 8),
              for (final e in info)
                Text(
                  '${e.key.replaceAll('_', ' ')}: ${e.value}',
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () async {
          final ok = await runAction(
            ctx,
            () => api.printEvent(orderId, printed: false),
            success: 'Gagal cetak tercatat.',
          );
          if (ok && ctx.mounted) Navigator.pop(ctx);
        },
        child: const Text('Gagal Cetak'),
      ),
      FilledButton(
        onPressed: () async {
          final ok = await runAction(
            ctx,
            () => api.printEvent(orderId, printed: true),
            success: 'Label tercatat sudah dicetak.',
          );
          if (ok && ctx.mounted) Navigator.pop(ctx);
        },
        child: const Text('Sudah Dicetak'),
      ),
    ],
  ),
);
