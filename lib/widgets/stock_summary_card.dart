import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../models/aid_package.dart';
import '../providers/package_providers.dart';
import 'section_widgets.dart';

/// Ringkasan stok aktiviti (baca sahaja): pakej diberi dan jumlah barang.
class StockSummaryCard extends ConsumerWidget {
  const StockSummaryCard({super.key, required this.activityId});
  final String activityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final counts = ref.watch(packageCountsProvider(activityId));
    final stock = ref.watch(stockSummaryProvider(activityId));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pakej diberi',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.xs),
          counts.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const Text('Tidak dapat dimuatkan.'),
            data: (list) => list.isEmpty
                ? const Text('Tiada pakej.')
                : Column(children: [
                    for (final c in list)
                      _SummaryRow(label: c.name, value: 'x${c.total}'),
                  ]),
          ),
          const Divider(height: AppSpace.xl),
          Text('Jumlah barang diperlukan',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.xs),
          stock.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const Text('Tidak dapat dimuatkan.'),
            data: (list) => list.isEmpty
                ? const Text('Belum ada pakej yang diberi.')
                : Column(children: [
                    for (final s in list)
                      _SummaryRow(
                          label: s.itemName,
                          value: '${formatQty(s.total)} ${s.unit}'),
                  ]),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: AppSpace.sm),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
