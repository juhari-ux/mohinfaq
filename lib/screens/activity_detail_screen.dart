import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/friendly_error.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../models/aid_package.dart';
import '../providers/activity_providers.dart';
import '../providers/package_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_widgets.dart';

/// Butiran aktiviti: pakej (admin urus) dan ringkasan stok.
class ActivityDetailScreen extends ConsumerWidget {
  const ActivityDetailScreen({super.key, required this.activity});
  final Activity activity;

  Future<void> _packageDialog(BuildContext context, WidgetRef ref, Activity a,
      [AidPackage? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Pakej baharu' : 'Ubah pakej'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  autofocus: true,
                  // Teks BM: jangan biar autocorrect menukar perkataan.
                  autocorrect: false,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama pakej',
                    hintText: 'cth. Pakej A',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama pakej diperlukan'
                      : (v.trim().length > 80 ? 'Maksimum 80 aksara' : null),
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: notesCtrl,
                  autocorrect: false,
                  minLines: 1,
                  maxLines: 3,
                  decoration:
                      const InputDecoration(labelText: 'Catatan (pilihan)'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text;
    final notes = notesCtrl.text;
    _disposeAfterClose([nameCtrl, notesCtrl]);
    if (ok != true || !context.mounted) return;
    final c = ref.read(packageActionControllerProvider.notifier);
    final r = existing == null
        ? await c.createPackage(activityId: a.id, name: name, notes: notes)
        : await c.updatePackage(id: existing.id, name: name, notes: notes);
    if (!context.mounted) return;
    _report(context, ref, r != null,
        existing == null ? 'Pakej dicipta' : 'Pakej dikemas kini');
  }

  /// showDialog selesai sebaik dialog di-pop, tetapi medan teksnya masih
  /// dilukis semasa animasi tutup. Melupuskan controller serta-merta
  /// menyebabkan ralat '_dependents.isEmpty', jadi tunggu animasi selesai.
  void _disposeAfterClose(List<TextEditingController> ctrls) {
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      for (final c in ctrls) {
        c.dispose();
      }
    });
  }

  void _report(BuildContext context, WidgetRef ref, bool ok, String success) {
    if (ok) {
      AppSnack.success(context, success);
    } else {
      AppSnack.error(context,
          friendlyError(ref.read(packageActionControllerProvider).error));
    }
  }

  Future<void> _itemDialog(BuildContext context, WidgetRef ref, AidPackage pkg,
      [AidPackageItem? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.itemName ?? '');
    final qtyCtrl = TextEditingController(
        text: existing == null ? '' : formatQty(existing.quantity));
    var unit = existing?.unit ?? kPackageUnits.first;
    final units = [
      ...kPackageUnits,
      if (!kPackageUnits.contains(unit)) unit,
    ];
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Tambah item' : 'Ubah item'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: true,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama item',
                      hintText: 'cth. beras',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama item diperlukan'
                        : (v.trim().length > 80 ? 'Maksimum 80 aksara' : null),
                  ),
                  const SizedBox(height: AppSpace.md),
                  TextFormField(
                    controller: qtyCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: const InputDecoration(labelText: 'Kuantiti'),
                    validator: (v) {
                      final n = double.tryParse(
                          (v ?? '').trim().replaceAll(',', '.'));
                      if (n == null || n <= 0) {
                        return 'Masukkan kuantiti lebih daripada 0';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpace.md),
                  DropdownButtonFormField<String>(
                    initialValue: unit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: [
                      for (final u in units)
                        DropdownMenuItem(value: u, child: Text(u)),
                    ],
                    onChanged: (v) => setState(() => unit = v ?? unit),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    final name = nameCtrl.text.trim();
    final qty = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    _disposeAfterClose([nameCtrl, qtyCtrl]);
    if (ok != true || !context.mounted) return;
    final c = ref.read(packageActionControllerProvider.notifier);
    final item = AidPackageItem(
      id: existing?.id ?? '',
      packageId: pkg.id,
      itemName: name,
      quantity: qty,
      unit: unit,
      sortOrder: existing?.sortOrder ?? pkg.items.length,
    );
    final r = existing == null
        ? await c.addItem(pkg.id, item)
        : await c.updateItem(item);
    if (!context.mounted) return;
    _report(context, ref, r != null,
        existing == null ? 'Item ditambah' : 'Item dikemas kini');
  }

  Future<bool> _confirm(BuildContext context,
      {required String title,
      required String body,
      required String action}) async {
    final scheme = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: scheme.error, foregroundColor: scheme.onError),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _deletePackage(
      BuildContext context, WidgetRef ref, AidPackage pkg) async {
    final ok = await _confirm(context,
        title: 'Padam pakej?',
        body:
            '"${pkg.name}" dan semua itemnya akan dipadam. Pakej yang sudah diberi kepada penerima tidak boleh dipadam.',
        action: 'Padam');
    if (!ok || !context.mounted) return;
    final done = await ref
        .read(packageActionControllerProvider.notifier)
        .deletePackage(pkg.id);
    if (!context.mounted) return;
    _report(context, ref, done, 'Pakej dipadam');
  }

  Future<void> _deleteItem(
      BuildContext context, WidgetRef ref, AidPackageItem item) async {
    final ok = await _confirm(context,
        title: 'Padam item?',
        body: '"${item.label}" akan dipadam daripada pakej.',
        action: 'Padam');
    if (!ok || !context.mounted) return;
    final done = await ref
        .read(packageActionControllerProvider.notifier)
        .deleteItem(item.id);
    if (!context.mounted) return;
    _report(context, ref, done, 'Item dipadam');
  }

  Future<void> _copy(BuildContext context, WidgetRef ref, Activity to) async {
    final all = ref.read(activityListProvider).valueOrNull ?? const [];
    final others = all.where((a) => a.id != to.id).toList();
    if (others.isEmpty) {
      AppSnack.error(context, 'Tiada aktiviti lain untuk disalin.');
      return;
    }
    final from = await showDialog<Activity>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Salin pakej dari...'),
        children: [
          for (final a in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, a),
              child: Text(a.name),
            ),
        ],
      ),
    );
    if (from == null || !context.mounted) return;
    final ok = await _confirm(context,
        title: 'Salin pakej?',
        body:
            'Pakej dari "${from.name}" akan disalin ke "${to.name}". Pakej yang namanya sudah wujud dilangkau.',
        action: 'Salin');
    if (!ok || !context.mounted) return;
    final n = await ref
        .read(packageActionControllerProvider.notifier)
        .copyFrom(from: from.id, to: to.id);
    if (!context.mounted) return;
    if (n == null) {
      _report(context, ref, false, '');
    } else {
      AppSnack.success(
          context, n == 0 ? 'Tiada pakej baharu disalin' : '$n pakej disalin');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final fresh = ref
        .watch(activityListProvider)
        .valueOrNull
        ?.where((a) => a.id == activity.id)
        .firstOrNull;
    final a = fresh ?? activity;
    final packages = ref.watch(packagesProvider(a.id));
    final counts = ref.watch(packageCountsProvider(a.id));
    final stock = ref.watch(stockSummaryProvider(a.id));
    final busy = ref.watch(packageActionControllerProvider).isLoading;

    final dates = (a.startsOn != null || a.endsOn != null)
        ? '${formatDateBm(a.startsOn)} - ${formatDateBm(a.endsOn)}'
        : 'Tarikh belum ditetapkan';

    return Scaffold(
      appBar: AppBar(title: const Text('Butiran Aktiviti')),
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
              const SizedBox(height: AppSpace.xl),
              SectionTitle(
                title: 'Pakej',
                icon: Icons.inventory_2_outlined,
                trailing: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
              ),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  FilledButton.icon(
                    onPressed: () => _packageDialog(context, ref, a),
                    icon: const Icon(Icons.add),
                    label: const Text('Pakej baharu'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _copy(context, ref, a),
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const Text('Salin dari aktiviti lain'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              packages.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => EmptyState(
                  title: 'Gagal dimuatkan',
                  subtitle: 'Sila semak sambungan internet dan cuba lagi.',
                  onRetry: () => ref.invalidate(packagesProvider(a.id)),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return const AppCard(
                      child: Text(
                          'Belum ada pakej. Cipta pakej baharu atau salin dari aktiviti lain.'),
                    );
                  }
                  return Column(
                    children: [
                      for (final p in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.sm),
                          child: _PackageCard(
                            pkg: p,
                            onEdit: () => _packageDialog(context, ref, a, p),
                            onDelete: () => _deletePackage(context, ref, p),
                            onAddItem: () => _itemDialog(context, ref, p),
                            onEditItem: (i) => _itemDialog(context, ref, p, i),
                            onDeleteItem: (i) => _deleteItem(context, ref, i),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpace.xl),
              const SectionTitle(
                  title: 'Ringkasan stok', icon: Icons.analytics_outlined),
              const SizedBox(height: AppSpace.sm),
              AppCard(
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
                                _SummaryRow(
                                    label: c.name, value: 'x${c.total}'),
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
              ),
            ],
          ),
        ),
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

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.pkg,
    required this.onEdit,
    required this.onDelete,
    required this.onAddItem,
    required this.onEditItem,
    required this.onDeleteItem,
  });
  final AidPackage pkg;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddItem;
  final void Function(AidPackageItem) onEditItem;
  final void Function(AidPackageItem) onDeleteItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(pkg.name,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              IconButton(
                tooltip: 'Ubah pakej',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Padam pakej',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              ),
            ],
          ),
          if ((pkg.notes ?? '').trim().isNotEmpty)
            Text(pkg.notes!.trim(), style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpace.xs),
          if (pkg.items.isEmpty)
            Text('Belum ada item.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          for (final i in pkg.items)
            Row(
              children: [
                Expanded(child: Text(i.label)),
                IconButton(
                  tooltip: 'Ubah item',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => onEditItem(i),
                ),
                IconButton(
                  tooltip: 'Padam item',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => onDeleteItem(i),
                ),
              ],
            ),
          const SizedBox(height: AppSpace.xs),
          TextButton.icon(
            onPressed: onAddItem,
            icon: const Icon(Icons.add),
            label: const Text('Tambah item'),
          ),
        ],
      ),
    );
  }
}
