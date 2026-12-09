import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../models/aid_record.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_providers.dart';
import '../providers/aid_status_providers.dart';
import '../providers/navigation_providers.dart';
import '../providers/recipient_providers.dart';
import '../screens/activity_form_screen.dart';
import '../widgets/account_menu.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_widgets.dart';
import '../widgets/skeleton.dart';

/// Tab Sumbangan (editor, admin): aktiviti semasa, kad angka, butang
/// "Beri sumbangan" dan sumbangan terkini dalam aktiviti semasa.
class HomeTabScreen extends ConsumerWidget {
  const HomeTabScreen({super.key});

  Future<void> _refresh(WidgetRef ref, String? activityId) async {
    ref.invalidate(activityListProvider);
    ref.invalidate(recipientListProvider);
    ref.invalidate(aidCountsProvider);
    if (activityId != null) {
      ref.invalidate(activityRecentAidProvider(activityId));
      ref.invalidate(aidRecipientIdsProvider(activityId));
    }
    try {
      await ref.read(activityListProvider.future);
    } catch (_) {
      // Ralat dipaparkan oleh keadaan error provider.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentAsync = ref.watch(currentActivityProvider);
    final isAdmin = ref.watch(isAdminProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sumbangan'),
        actions: const [AccountMenu()],
      ),
      body: currentAsync.when(
        loading: () => const SkeletonList(count: 3),
        error: (e, _) => EmptyState(
          title: 'Gagal dimuatkan',
          subtitle: 'Sila semak sambungan internet dan cuba lagi.',
          onRetry: () => ref.invalidate(activityListProvider),
        ),
        data: (activity) => RefreshIndicator(
          onRefresh: () => _refresh(ref, activity?.id),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              _CurrentActivityCard(activity: activity, isAdmin: isAdmin),
              const SizedBox(height: AppSpace.md),
              if (activity != null) ...[
                const _StatsRow(),
                const SizedBox(height: AppSpace.lg),
              ],
              _GiveButton(activity: activity, isAdmin: isAdmin),
              if (activity != null) ...[
                const SizedBox(height: AppSpace.xl),
                const SectionTitle(
                    title: 'Sumbangan terkini', icon: Icons.history),
                const SizedBox(height: AppSpace.sm),
                _RecentList(activityId: activity.id),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Butang utama "Beri sumbangan": aktif hanya bila aktiviti sedang berjalan.
/// Bila kelabu, sebab ditulis di bawah (dan dibaca oleh pembaca skrin).
class _GiveButton extends ConsumerWidget {
  const _GiveButton({required this.activity, required this.isAdmin});
  final Activity? activity;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final a = activity;
    final status = a?.statusOn() ?? ActivityStatus.none;
    final open = status == ActivityStatus.open;
    final reason = switch (status) {
      ActivityStatus.none => 'Tiada aktiviti semasa',
      ActivityStatus.notStarted =>
        'Aktiviti belum bermula. Bermula ${formatDateBm(a!.startsOn)}',
      ActivityStatus.ended =>
        'Aktiviti sudah tamat pada ${formatDateBm(a!.endsOn)}',
      ActivityStatus.open => null,
    };
    final muted = theme.colorScheme.onSurfaceVariant;

    final button = SizedBox(
      width: double.infinity,
      height: 64,
      child: FilledButton.icon(
        onPressed:
            open ? () => Navigator.of(context).pushNamed(AppRoutes.add) : null,
        icon: const Icon(Icons.volunteer_activism),
        label: const Text('Beri sumbangan'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(64),
          textStyle: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        open
            ? button
            : Semantics(
                label: 'Beri sumbangan. Tidak tersedia. $reason',
                excludeSemantics: true,
                child: button),
        if (reason != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(reason,
              style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          if (status == ActivityStatus.none)
            if (isAdmin)
              Text('Tetapkan aktiviti semasa dalam tab Aktiviti.',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted))
            else
              Text('Minta admin tetapkan aktiviti semasa.',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted))
          else if (isAdmin)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ActivityFormScreen(initial: a))),
                child: const Text('Ubah tarikh aktiviti'),
              ),
            )
          else
            Text('Minta admin ubah tarikh aktiviti',
                style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      ],
    );
  }
}

class _CurrentActivityCard extends ConsumerWidget {
  const _CurrentActivityCard({required this.activity, required this.isAdmin});
  final Activity? activity;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final a = activity;
    final dates = a == null || (a.startsOn == null && a.endsOn == null)
        ? null
        : '${formatDateBm(a.startsOn)} - ${formatDateBm(a.endsOn)}';
    return AppCard(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg, vertical: AppSpace.md),
      onTap: isAdmin
          ? () => ref.read(tabRequestProvider.notifier).state = AppTab.aktiviti
          : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: .2),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.event_available_outlined,
                color: AppColors.gold),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a == null ? 'Tiada aktiviti semasa' : a.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (dates != null)
                  Text(dates,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          if (isAdmin) const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _StatsRow extends ConsumerWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(recipientListProvider).valueOrNull?.length;
    final counts = ref.watch(aidCountsProvider).valueOrNull;
    final received = ref.watch(currentAidRecipientIdsProvider).valueOrNull;
    String fmt(int? n) => n == null ? '-' : '$n';
    final stats = [
      ('Penerima', fmt(total)),
      ('Terima', fmt(received?.length)),
      ('Berulang', fmt(counts?.values.where((c) => c > 1).length)),
    ];
    final theme = Theme.of(context);
    return Row(
      children: [
        for (var n = 0; n < stats.length; n++) ...[
          if (n > 0) const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md, vertical: AppSpace.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stats[n].$2,
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    Text(stats[n].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

String _describe(AidRecord r) {
  if (r.packages.isNotEmpty || r.items.isNotEmpty) {
    return [
      ...r.packages.map((p) => '${p.package?.name ?? 'Pakej'} x${p.quantity}'),
      ...r.items.map((i) => i.label),
    ].join(', ');
  }
  final type = kAidTypes[r.aidType] ?? 'Sumbangan';
  final amount = r.amountRm;
  if (r.aidType == 'tunai' && amount != null) {
    return '$type RM${amount.toStringAsFixed(2)}';
  }
  return type;
}

class _RecentList extends ConsumerWidget {
  const _RecentList({required this.activityId});
  final String activityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activityRecentAidProvider(activityId));
    final recipients = ref.watch(recipientListProvider).valueOrNull ?? const [];
    final theme = Theme.of(context);

    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpace.xl),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => EmptyState(
        title: 'Gagal dimuatkan',
        subtitle: 'Sila semak sambungan internet dan cuba lagi.',
        onRetry: () => ref.invalidate(activityRecentAidProvider(activityId)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const AppCard(
              child: Text('Belum ada sumbangan dalam aktiviti ini.'));
        }
        return Column(
          children: [
            for (final c in list)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg, vertical: AppSpace.md),
                  onTap: () {
                    final r = recipients
                        .where((x) => x.id == c.record.recipientId)
                        .firstOrNull;
                    if (r != null) {
                      Navigator.of(context)
                          .pushNamed(AppRoutes.detail, arguments: r);
                    }
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.recipientName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            Text(_describe(c.record),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Text(relativeTimeBm(c.record.givenAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
