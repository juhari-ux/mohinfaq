import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../core/friendly_error.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../providers/activity_providers.dart';
import '../widgets/account_menu.dart';
import '../widgets/app_snack.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_widgets.dart';
import '../widgets/skeleton.dart';
import 'activity_detail_screen.dart';
import 'activity_form_screen.dart';

/// Dialog pengesahan lalu tetapkan [a] sebagai aktiviti semasa.
Future<void> setCurrentActivity(
    BuildContext context, WidgetRef ref, Activity a) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.swap_horiz),
      title: const Text('Jadikan aktiviti semasa?'),
      content: Text(
          '"${a.name}" akan menjadi aktiviti semasa. Rekod bantuan baharu akan dikaitkan dengannya.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Jadikan semasa'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final done = await ref
      .read(activityActionControllerProvider.notifier)
      .setCurrent(a.id);
  if (!context.mounted) return;
  if (done) {
    AppSnack.success(context, '"${a.name}" kini aktiviti semasa');
  } else {
    final err = ref.read(activityActionControllerProvider).error;
    AppSnack.error(context, friendlyError(err));
  }
}

/// Urus aktiviti (admin sahaja).
class ActivitiesScreen extends ConsumerWidget {
  const ActivitiesScreen({super.key});

  void _openForm(BuildContext context, [Activity? a]) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ActivityFormScreen(initial: a),
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activityListProvider);
    final busy = ref.watch(activityActionControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aktiviti'),
        actions: const [AccountMenu()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Aktiviti baharu'),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const SkeletonList(count: 4),
          error: (e, _) => EmptyState(
            title: 'Gagal dimuatkan',
            subtitle: 'Sila semak sambungan internet dan cuba lagi.',
            onRetry: () => ref.invalidate(activityListProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState(
                title: 'Belum ada aktiviti',
                subtitle:
                    'Tekan "Aktiviti baharu" untuk mencipta aktiviti pertama, kemudian jadikan ia aktiviti semasa.',
              );
            }
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(activityListProvider);
                try {
                  await ref.read(activityListProvider.future);
                } catch (_) {}
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.sm, AppSpace.lg, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpace.sm),
                itemBuilder: (_, i) => _ActivityCard(
                  activity: list[i],
                  busy: busy,
                  onOpen: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              ActivityDetailScreen(activity: list[i]))),
                  onEdit: () => _openForm(context, list[i]),
                  onSetCurrent: () => setCurrentActivity(context, ref, list[i]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.busy,
    required this.onOpen,
    required this.onEdit,
    required this.onSetCurrent,
  });
  final VoidCallback onOpen;
  final Activity activity;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onSetCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final dates = (activity.startsOn != null || activity.endsOn != null)
        ? '${formatDateBm(activity.startsOn)} - ${formatDateBm(activity.endsOn)}'
        : 'Tarikh belum ditetapkan';

    return AppCard(
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(activity.name,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    if (activity.isCurrent) ...[
                      const SizedBox(width: AppSpace.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                        ),
                        child: const Text('Semasa',
                            style: TextStyle(
                                color: AppColors.text,
                                fontSize: 12,
                                fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(dates,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                if ((activity.notes ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(activity.notes!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Tindakan aktiviti',
            enabled: !busy,
            onSelected: (v) {
              if (v == 'edit') onEdit();
              if (v == 'current') onSetCurrent();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Ubah')),
              if (!activity.isCurrent)
                const PopupMenuItem(
                    value: 'current', child: Text('Jadikan semasa')),
            ],
          ),
        ],
      ),
    );
  }
}
