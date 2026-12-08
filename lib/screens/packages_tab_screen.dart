import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../models/activity.dart';
import '../models/aid_package.dart';
import '../providers/activity_providers.dart';
import '../providers/navigation_providers.dart';
import '../providers/package_providers.dart';
import '../widgets/account_menu.dart';
import '../widgets/empty_state.dart';
import '../widgets/package_card.dart';
import '../widgets/package_dialogs.dart';
import '../widgets/section_widgets.dart';
import '../widgets/skeleton.dart';

enum _Section { packages, items }

/// Tab Pakej (admin): bahagian Pakej per aktiviti dan katalog Item.
class PackagesTabScreen extends ConsumerStatefulWidget {
  const PackagesTabScreen({super.key});

  @override
  ConsumerState<PackagesTabScreen> createState() => _PackagesTabScreenState();
}

class _PackagesTabScreenState extends ConsumerState<PackagesTabScreen> {
  _Section _section = _Section.packages;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pakej'),
        actions: const [AccountMenu()],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<_Section>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                        value: _Section.packages,
                        icon: Icon(Icons.inventory_2_outlined),
                        label: Text('Pakej')),
                    ButtonSegment(
                        value: _Section.items,
                        icon: Icon(Icons.category_outlined),
                        label: Text('Item')),
                  ],
                  selected: {_section},
                  onSelectionChanged: (s) => setState(() => _section = s.first),
                ),
              ),
            ),
            Expanded(
              child: _section == _Section.packages
                  ? _PackagesSection(
                      onGoToItems: () =>
                          setState(() => _section = _Section.items))
                  : const _ItemsSection(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackagesSection extends ConsumerWidget {
  const _PackagesSection({required this.onGoToItems});
  final VoidCallback onGoToItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activities = ref.watch(activityListProvider);
    final id = ref.watch(effectiveActivityIdProvider);
    final busy = ref.watch(packageActionControllerProvider).isLoading;

    return activities.when(
      loading: () => const SkeletonList(count: 3),
      error: (e, _) => EmptyState(
        title: 'Gagal dimuatkan',
        subtitle: 'Sila semak sambungan internet dan cuba lagi.',
        onRetry: () => ref.invalidate(activityListProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyState(
            title: 'Belum ada aktiviti',
            subtitle: 'Cipta aktiviti dalam tab Aktiviti dahulu.',
          );
        }
        final Activity a =
            list.where((x) => x.id == id).firstOrNull ?? list.first;
        final packages = ref.watch(packagesProvider(a.id));
        return AbsorbPointer(
          absorbing: busy,
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(packagesProvider(a.id));
              try {
                await ref.read(packagesProvider(a.id).future);
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, 0, AppSpace.lg, AppSpace.xl * 3),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(a.id),
                  initialValue: a.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Aktiviti'),
                  items: [
                    for (final x in list)
                      DropdownMenuItem(
                        value: x.id,
                        child: Text(x.isCurrent ? '${x.name} (semasa)' : x.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) =>
                      ref.read(selectedActivityIdProvider.notifier).state = v,
                ),
                const SizedBox(height: AppSpace.md),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    FilledButton.icon(
                      onPressed: () => packageDialog(context, ref, a),
                      icon: const Icon(Icons.add),
                      label: const Text('Pakej baharu'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => copyPackages(context, ref, a),
                      icon: const Icon(Icons.copy_all_outlined),
                      label: const Text('Salin dari aktiviti lain'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                packages.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpace.xl),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => EmptyState(
                    title: 'Gagal dimuatkan',
                    subtitle: 'Sila semak sambungan internet dan cuba lagi.',
                    onRetry: () => ref.invalidate(packagesProvider(a.id)),
                  ),
                  data: (pkgs) {
                    if (pkgs.isEmpty) {
                      return Column(
                        children: [
                          AppCard(
                              child: Text('Belum ada pakej dalam ${a.name}.')),
                          TextButton(
                            onPressed: onGoToItems,
                            child: const Text('Urus katalog item'),
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        for (final p in pkgs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.sm),
                            child: PackageCard(
                              pkg: p,
                              onEdit: () => packageDialog(context, ref, a, p),
                              onDelete: () => deletePackage(context, ref, p),
                              onAddItem: () =>
                                  packageItemDialog(context, ref, p),
                              onEditItem: (i) =>
                                  packageItemDialog(context, ref, p, i),
                              onDeleteItem: (i) =>
                                  deletePackageItem(context, ref, i),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ItemsSection extends ConsumerStatefulWidget {
  const _ItemsSection();

  @override
  ConsumerState<_ItemsSection> createState() => _ItemsSectionState();
}

class _ItemsSectionState extends ConsumerState<_ItemsSection> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(aidItemsProvider);
    final busy = ref.watch(aidItemActionControllerProvider).isLoading;
    final theme = Theme.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();

    return async.when(
      loading: () => const SkeletonList(count: 4),
      error: (e, _) => EmptyState(
        title: 'Gagal dimuatkan',
        subtitle: 'Sila semak sambungan internet dan cuba lagi.',
        onRetry: () => ref.invalidate(aidItemsProvider),
      ),
      data: (all) {
        final items = [
          for (final i in all)
            if (q.isEmpty || i.name.toLowerCase().contains(q)) i,
        ];
        return AbsorbPointer(
          absorbing: busy,
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(aidItemsProvider);
              try {
                await ref.read(aidItemsProvider.future);
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, 0, AppSpace.lg, AppSpace.xl * 3),
              children: [
                TextField(
                  controller: _searchCtrl,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Cari item...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => catalogItemDialog(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Item baharu'),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                if (all.isEmpty)
                  const AppCard(
                      child: Text(
                          'Belum ada item. Tambah item dahulu sebelum buat pakej.'))
                else if (items.isEmpty)
                  const AppCard(child: Text('Tiada item sepadan.'))
                else
                  for (final i in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: _ItemTile(item: i, theme: theme),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.item, required this.theme});
  final AidItem item;
  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = theme.colorScheme.onSurfaceVariant;
    return AppCard(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg, vertical: AppSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: item.isArchived ? muted : null)),
                Text(
                    item.isArchived
                        ? 'Unit: ${item.unit} · Diarkib'
                        : 'Unit: ${item.unit}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ubah item',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => catalogItemDialog(context, ref, item),
          ),
          IconButton(
            tooltip: item.isArchived ? 'Pulihkan item' : 'Arkibkan item',
            icon: Icon(item.isArchived
                ? Icons.unarchive_outlined
                : Icons.archive_outlined),
            onPressed: () => toggleArchiveItem(context, ref, item),
          ),
        ],
      ),
    );
  }
}
