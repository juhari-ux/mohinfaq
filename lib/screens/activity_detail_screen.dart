import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../providers/activity_providers.dart';
import '../providers/navigation_providers.dart';
import '../widgets/section_widgets.dart';
import 'activities_screen.dart' show setCurrentActivity;
import 'activity_form_screen.dart';

/// Butiran aktiviti: maklumat, jadikan semasa, ubah, dan pautan ke tab Pakej.
/// Pakej dan ringkasan stok sudah dipindah ke tab Pakej dan Laporan.
class ActivityDetailScreen extends ConsumerWidget {
  const ActivityDetailScreen({super.key, required this.activity});
  final Activity activity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final fresh = ref
        .watch(activityListProvider)
        .valueOrNull
        ?.where((a) => a.id == activity.id)
        .firstOrNull;
    final a = fresh ?? activity;
    final busy = ref.watch(activityActionControllerProvider).isLoading;

    final dates = (a.startsOn != null || a.endsOn != null)
        ? '${formatDateBm(a.startsOn)} - ${formatDateBm(a.endsOn)}'
        : 'Tarikh belum ditetapkan';

    return Scaffold(
      appBar: AppBar(title: const Text('Butiran aktiviti')),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              HeaderCard(
                title: a.name,
                subtitle: a.isCurrent ? 'Aktiviti semasa · $dates' : dates,
                icon: Icons.event_note_outlined,
              ),
              if ((a.notes ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                Text(a.notes!.trim(), style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: AppSpace.xl),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  if (!a.isCurrent)
                    FilledButton.icon(
                      onPressed: () => setCurrentActivity(context, ref, a),
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Jadikan aktiviti semasa'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => ActivityFormScreen(initial: a))),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Ubah'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              AppCard(
                onTap: () {
                  ref.read(selectedActivityIdProvider.notifier).state = a.id;
                  ref.read(tabRequestProvider.notifier).state = AppTab.pakej;
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Row(
                  children: [
                    Icon(Icons.inventory_2_outlined),
                    SizedBox(width: AppSpace.md),
                    Expanded(
                        child: Text('Urus pakej aktiviti ini',
                            style: TextStyle(fontWeight: FontWeight.w700))),
                    Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
