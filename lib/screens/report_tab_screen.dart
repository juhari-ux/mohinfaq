import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_providers.dart';
import '../providers/navigation_providers.dart';
import '../providers/package_providers.dart';
import '../providers/recipient_providers.dart';
import '../providers/aid_status_providers.dart';
import '../widgets/account_menu.dart';
import '../widgets/map_view.dart';
import '../widgets/section_widgets.dart';
import '../widgets/stock_summary_card.dart';

/// Tab Laporan. Semua: peta. Editor dan admin: pemilih aktiviti, kad angka
/// (ketik untuk tapis pin) dan ringkasan stok (baca sahaja).
class ReportTabScreen extends ConsumerStatefulWidget {
  const ReportTabScreen({super.key});

  @override
  ConsumerState<ReportTabScreen> createState() => _ReportTabScreenState();
}

class _ReportTabScreenState extends ConsumerState<ReportTabScreen> {
  MapFilter _filter = MapFilter.all;

  Future<void> _refresh(String? activityId) async {
    ref.invalidate(recipientListProvider);
    ref.invalidate(activityListProvider);
    ref.invalidate(aidCountsProvider);
    if (activityId != null) {
      ref.invalidate(aidRecipientIdsProvider(activityId));
      ref.invalidate(stockSummaryProvider(activityId));
      ref.invalidate(packageCountsProvider(activityId));
    }
    try {
      await ref.read(recipientListProvider.future);
    } catch (_) {
      // Ralat dipaparkan oleh keadaan error provider.
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = ref.watch(canEditProvider);
    final activityId = ref.watch(effectiveActivityIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: const [AccountMenu()],
      ),
      body: !canEdit
          // Anon/pending: peta sahaja, pin satu warna, tiada status.
          ? const MapView()
          : RefreshIndicator(
              onRefresh: () => _refresh(activityId),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpace.lg),
                children: [
                  const _ActivityPicker(),
                  const SizedBox(height: AppSpace.md),
                  if (activityId == null)
                    const AppCard(
                        child: Text(
                            'Tiada aktiviti semasa. Status penerima dan ringkasan stok muncul selepas admin menetapkan aktiviti semasa.'))
                  else
                    _StatsAndMap(
                      activityId: activityId,
                      filter: _filter,
                      onFilter: (f) => setState(() => _filter = f),
                    ),
                  if (activityId == null) ...[
                    const SizedBox(height: AppSpace.md),
                    const SizedBox(height: 320, child: MapView()),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ActivityPicker extends ConsumerWidget {
  const _ActivityPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(activityListProvider).valueOrNull ?? const [];
    final id = ref.watch(effectiveActivityIdProvider);
    if (list.isEmpty) return const SizedBox.shrink();
    return DropdownButtonFormField<String>(
      key: ValueKey(id),
      initialValue: list.any((a) => a.id == id) ? id : null,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Aktiviti'),
      items: [
        for (final a in list)
          DropdownMenuItem(
            value: a.id,
            child: Text(a.isCurrent ? '${a.name} (semasa)' : a.name,
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => ref.read(selectedActivityIdProvider.notifier).state = v,
    );
  }
}

class _StatsAndMap extends ConsumerWidget {
  const _StatsAndMap(
      {required this.activityId, required this.filter, required this.onFilter});
  final String activityId;
  final MapFilter filter;
  final ValueChanged<MapFilter> onFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(recipientListProvider).valueOrNull?.length;
    final receivedAsync = ref.watch(aidRecipientIdsProvider(activityId));
    final received = receivedAsync.valueOrNull;
    final counts = ref.watch(aidCountsProvider).valueOrNull;
    final repeat = counts?.values.where((c) => c > 1).length;
    final notReceived =
        (total != null && received != null) ? total - received.length : null;

    String fmt(int? n) => n == null ? '-' : '$n';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            _StatTile(
              label: 'Penerima',
              value: fmt(total),
              selected: filter == MapFilter.all,
              onTap: () => onFilter(MapFilter.all),
            ),
            _StatTile(
              label: 'Sudah terima',
              value: fmt(received?.length),
              selected: filter == MapFilter.received,
              onTap: () => onFilter(MapFilter.received),
            ),
            _StatTile(
              label: 'Belum terima',
              value: fmt(notReceived),
              selected: filter == MapFilter.notReceived,
              onTap: () => onFilter(MapFilter.notReceived),
            ),
            _StatTile(label: 'Berulang', value: fmt(repeat)),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        // Pin ikut aktiviti dipilih: status sama seperti kad angka.
        SizedBox(
          height: 340,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: MapView(
                receivedIds: received ?? const <String>{}, filter: filter),
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        const SectionTitle(
            title: 'Ringkasan stok', icon: Icons.analytics_outlined),
        const SizedBox(height: AppSpace.sm),
        StockSummaryCard(activityId: activityId),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(
      {required this.label,
      required this.value,
      this.selected = false,
      this.onTap});
  final String label;
  final String value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width =
        (MediaQuery.sizeOf(context).width - AppSpace.lg * 2 - AppSpace.sm) / 2;
    return SizedBox(
      width: width,
      child: Semantics(
        button: onTap != null,
        selected: selected,
        label: '$label $value',
        child: Card(
          shape: selected
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  side: BorderSide(color: theme.colorScheme.primary, width: 2),
                )
              : null,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
