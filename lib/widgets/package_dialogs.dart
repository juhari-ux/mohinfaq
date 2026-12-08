import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/friendly_error.dart';
import '../models/activity.dart';
import '../models/aid_package.dart';
import '../providers/activity_providers.dart';
import '../providers/package_providers.dart';
import 'app_snack.dart';
import 'dialog_helpers.dart';

Future<void> packageDialog(BuildContext context, WidgetRef ref, Activity a,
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
  disposeAfterClose([nameCtrl, notesCtrl]);
  if (ok != true || !context.mounted) return;
  final c = ref.read(packageActionControllerProvider.notifier);
  final r = existing == null
      ? await c.createPackage(activityId: a.id, name: name, notes: notes)
      : await c.updatePackage(id: existing.id, name: name, notes: notes);
  if (!context.mounted) return;
  reportPackageResult(context, ref, r != null,
      existing == null ? 'Pakej dicipta' : 'Pakej dikemas kini');
}

void reportPackageResult(
    BuildContext context, WidgetRef ref, bool ok, String success) {
  if (ok) {
    AppSnack.success(context, success);
  } else {
    AppSnack.error(context,
        friendlyError(ref.read(packageActionControllerProvider).error));
  }
}

Future<void> packageItemDialog(
    BuildContext context, WidgetRef ref, AidPackage pkg,
    [AidPackageItem? existing]) async {
  final qtyCtrl = TextEditingController(
      text: existing == null ? '' : formatQty(existing.quantity));
  final catalog = await ref.read(aidItemsProvider.future);
  if (!context.mounted) return;
  final choices = [
    for (final i in catalog)
      if (!i.isArchived || i.id == existing?.itemId) i,
  ];
  String? itemId = existing?.itemId;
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
                DropdownButtonFormField<String>(
                  initialValue: itemId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Item'),
                  items: [
                    for (final i in choices)
                      DropdownMenuItem(
                          value: i.id, child: Text('${i.name} (${i.unit})')),
                  ],
                  validator: (v) => v == null ? 'Pilih item' : null,
                  onChanged: (v) => setState(() => itemId = v),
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
                    final n =
                        double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                    if (n == null || n <= 0) {
                      return 'Masukkan kuantiti lebih daripada 0';
                    }
                    return null;
                  },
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
  final qty = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
  disposeAfterClose([qtyCtrl]);
  if (ok != true || !context.mounted) return;
  final c = ref.read(packageActionControllerProvider.notifier);
  final item = AidPackageItem(
    id: existing?.id ?? '',
    packageId: pkg.id,
    itemId: itemId ?? '',
    quantity: qty,
    sortOrder: existing?.sortOrder ?? pkg.items.length,
  );
  final r = existing == null
      ? await c.addItem(pkg.id, item)
      : await c.updateItem(item);
  if (!context.mounted) return;
  reportPackageResult(context, ref, r != null,
      existing == null ? 'Item ditambah' : 'Item dikemas kini');
}

Future<void> deletePackage(
    BuildContext context, WidgetRef ref, AidPackage pkg) async {
  final ok = await confirmDialog(context,
      title: 'Padam pakej?',
      body:
          '"${pkg.name}" dan semua itemnya akan dipadam. Pakej yang sudah diberi kepada penerima tidak boleh dipadam.',
      action: 'Padam');
  if (!ok || !context.mounted) return;
  final done = await ref
      .read(packageActionControllerProvider.notifier)
      .deletePackage(pkg.id);
  if (!context.mounted) return;
  reportPackageResult(context, ref, done, 'Pakej dipadam');
}

Future<void> deletePackageItem(
    BuildContext context, WidgetRef ref, AidPackageItem item) async {
  final ok = await confirmDialog(context,
      title: 'Padam item?',
      body: '"${item.label}" akan dipadam daripada pakej.',
      action: 'Padam');
  if (!ok || !context.mounted) return;
  final done = await ref
      .read(packageActionControllerProvider.notifier)
      .deleteItem(item.id);
  if (!context.mounted) return;
  reportPackageResult(context, ref, done, 'Item dipadam');
}

Future<void> copyPackages(
    BuildContext context, WidgetRef ref, Activity to) async {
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
  final ok = await confirmDialog(context,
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
    reportPackageResult(context, ref, false, '');
  } else {
    AppSnack.success(
        context, n == 0 ? 'Tiada pakej baharu disalin' : '$n pakej disalin');
  }
}

/// Dialog nama + unit lalai untuk item katalog. Pulang true bila disimpan.
Future<void> catalogItemDialog(BuildContext context, WidgetRef ref,
    [AidItem? existing]) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  // Unit mesti dari senarai tetap: DB menolak unit lain (check constraint).
  String? unit = kPackageUnits.contains(existing?.unit) ? existing!.unit : null;
  final formKey = GlobalKey<FormState>();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(existing == null ? 'Item baharu' : 'Ubah item'),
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
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Nama item', hintText: 'cth. Beras'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama item diperlukan'
                    : null,
              ),
              const SizedBox(height: AppSpace.md),
              DropdownButtonFormField<String>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: [
                  for (final u in kPackageUnits)
                    DropdownMenuItem(value: u, child: Text(u)),
                ],
                onChanged: (v) => unit = v,
                validator: (v) => v == null ? 'Pilih unit' : null,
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
  disposeAfterClose([nameCtrl]);
  if (ok != true || unit == null || !context.mounted) return;
  final c = ref.read(aidItemActionControllerProvider.notifier);
  final r = existing == null
      ? await c.create(name: name, unit: unit!)
      : await c.update(id: existing.id, name: name, unit: unit!);
  if (!context.mounted) return;
  _reportItemResult(context, ref, r != null,
      existing == null ? 'Item ditambah ke katalog' : 'Item dikemas kini');
}

/// Arkib atau nyahark item katalog (arkib = sorok, bukan padam).
Future<void> toggleArchiveItem(
    BuildContext context, WidgetRef ref, AidItem item) async {
  final c = ref.read(aidItemActionControllerProvider.notifier);
  if (item.isArchived) {
    final r = await c.unarchive(item.id);
    if (!context.mounted) return;
    _reportItemResult(context, ref, r != null, '"${item.name}" dipulihkan');
    return;
  }
  final ok = await confirmDialog(context,
      title: 'Arkibkan item?',
      body:
          '"${item.name}" tidak lagi muncul dalam pemilih item, tetapi kekal pada pakej dan rekod lama.',
      action: 'Arkibkan',
      destructive: false);
  if (!ok || !context.mounted) return;
  final r = await c.archive(item.id);
  if (!context.mounted) return;
  _reportItemResult(context, ref, r != null, '"${item.name}" diarkibkan');
}

void _reportItemResult(
    BuildContext context, WidgetRef ref, bool ok, String success) {
  if (ok) {
    AppSnack.success(context, success);
  } else {
    AppSnack.error(context,
        friendlyError(ref.read(aidItemActionControllerProvider).error));
  }
}
