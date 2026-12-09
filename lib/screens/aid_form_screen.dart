import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/data_exception.dart';
import '../core/friendly_error.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../models/aid_package.dart';
import '../models/aid_record.dart';
import '../models/recipient.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_providers.dart';
import '../providers/package_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/section_widgets.dart';

/// Satu item katalog yang dipilih dalam skrin sumbangan.
class _PickedItem {
  _PickedItem(this.id, this.name, this.unit, this.qty);
  final String id;
  final String name;
  final String unit;
  double qty;
}

/// Skrin sumbangan: satu skrin untuk baru ([record] == null) dan ubah.
/// Pakej (stepper), item katalog (bottom sheet) dan butiran lain (pilihan).
/// Jenis bantuan tidak dipilih: DB menetapkannya.
class AidFormScreen extends ConsumerStatefulWidget {
  const AidFormScreen({super.key, required this.recipient, this.record});
  final Recipient recipient;
  final AidRecord? record;

  @override
  ConsumerState<AidFormScreen> createState() => _AidFormScreenState();
}

class _AidFormScreenState extends ConsumerState<AidFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _detailsCtrl = ExpansibleController();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _householdCtrl;
  late final TextEditingController _incomeCtrl;
  late final TextEditingController _notesCtrl;
  final _householdFocus = FocusNode();
  final _incomeFocus = FocusNode();
  final _notesFocus = FocusNode();

  /// Rekod yang sedang diubah (null = baru). Boleh bertukar ke mod ubah
  /// selepas ralat pendua.
  AidRecord? _record;
  String? _housing;
  late Set<String> _tags;
  late Map<String, int> _pkgQty;
  late List<_PickedItem> _items;
  late DateTime _givenAt;
  bool _emptyError = false;
  bool _saved = false;
  late String _initialSig;

  bool get _isEdit => _record != null;

  String _num(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  @override
  void initState() {
    super.initState();
    _record = widget.record;
    final r = _record;
    _amountCtrl = TextEditingController(text: _num(r?.amountRm));
    _householdCtrl =
        TextEditingController(text: r?.householdSize?.toString() ?? '');
    _incomeCtrl = TextEditingController(text: _num(r?.monthlyIncomeRm));
    _notesCtrl = TextEditingController(text: r?.notes ?? '');
    _housing = r?.housing;
    _tags = {...?r?.tags};
    _pkgQty = {
      for (final p in r?.packages ?? const <AidRecordPackage>[])
        p.packageId: p.quantity
    };
    _items = [
      for (final i in r?.items ?? const <AidRecordItem>[])
        _PickedItem(i.itemId, i.itemName, i.unit, i.quantity),
    ];
    _givenAt = r?.givenAt?.toLocal() ?? DateTime.now();
    _initialSig = _signature();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _householdCtrl.dispose();
    _incomeCtrl.dispose();
    _notesCtrl.dispose();
    _householdFocus.dispose();
    _incomeFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  /// Ringkasan keadaan skrin untuk mengesan perubahan belum disimpan.
  String _signature() {
    final pk = _pkgQty.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final it = [..._items]..sort((a, b) => a.id.compareTo(b.id));
    final tags = _tags.toList()..sort();
    return [
      _amountCtrl.text.trim(),
      _householdCtrl.text.trim(),
      _incomeCtrl.text.trim(),
      _notesCtrl.text.trim(),
      _housing ?? '',
      tags.join(','),
      pk.map((e) => '${e.key}:${e.value}').join(','),
      it.map((e) => '${e.id}:${e.qty}').join(','),
      _isEdit ? _givenAt.toIso8601String() : '',
    ].join('|');
  }

  bool get _dirty => _signature() != _initialSig;

  bool get _hasDetails =>
      _amountCtrl.text.trim().isNotEmpty ||
      _householdCtrl.text.trim().isNotEmpty ||
      _incomeCtrl.text.trim().isNotEmpty ||
      _notesCtrl.text.trim().isNotEmpty ||
      _housing != null ||
      _tags.isNotEmpty;

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan yang belum disimpan akan hilang.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Teruskan mengedit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _givenAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _givenAt = picked);
  }

  double? _parseMoney(String s) =>
      s.trim().isEmpty ? null : double.tryParse(s.trim().replaceAll(',', '.'));

  String? _validateMoney(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final n = _parseMoney(s);
    if (n == null || n < 0) return 'Masukkan jumlah yang sah';
    return null;
  }

  String? _validateInt(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n == null || n < 1 || n > 50) return 'Masukkan nombor 1 hingga 50';
    return null;
  }

  Future<void> _addItem() async {
    final picked = await showModalBottomSheet<AidItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ItemSheet(selectedIds: {for (final i in _items) i.id}),
    );
    if (picked == null || !mounted) return;
    if (_items.any((i) => i.id == picked.id)) return;
    setState(() {
      _items.add(_PickedItem(picked.id, picked.name, picked.unit, 1));
      _emptyError = false;
    });
  }

  Future<void> _save(Activity? activity) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      // Medan tidak sah mungkin tersembunyi dalam "Butiran lain".
      _detailsCtrl.expand();
      return;
    }
    final activityId = _record?.activityId ?? activity?.id;
    if (activityId == null) return;

    final packages = [
      for (final e in _pkgQty.entries)
        if (e.value > 0) AidRecordPackage(packageId: e.key, quantity: e.value),
    ];
    final amount = _parseMoney(_amountCtrl.text);
    if (packages.isEmpty && _items.isEmpty && (amount ?? 0) <= 0) {
      setState(() => _emptyError = true);
      return;
    }

    final record = AidRecord(
      id: _record?.id ?? '',
      activityId: activityId,
      recipientId: widget.recipient.id,
      // Jenis bantuan ditetapkan oleh DB (pakej / barang / tunai).
      aidType: null,
      amountRm: amount,
      householdSize: int.tryParse(_householdCtrl.text.trim()),
      monthlyIncomeRm: _parseMoney(_incomeCtrl.text),
      housing: _housing,
      tags: _tags.toList(),
      notes: _notesCtrl.text,
      givenAt: _givenAt,
      packages: packages,
      items: [
        for (final i in _items)
          AidRecordItem(
              itemId: i.id, itemName: i.name, unit: i.unit, quantity: i.qty),
      ],
    );

    final result =
        await ref.read(aidActionControllerProvider.notifier).save(record);
    if (!mounted) return;
    if (result != null) {
      _saved = true;
      AppSnack.success(
          context, _isEdit ? 'Sumbangan dikemas kini' : 'Sumbangan disimpan');
      Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    final err = ref.read(aidActionControllerProvider).error;
    if (err is DataException && err.message == kAidDuplicateMessage) {
      await _duplicateDialog(activityId);
    } else {
      AppSnack.error(context, 'Gagal menyimpan. ${friendlyError(err)}');
    }
  }

  /// Penerima baru sahaja menerima sumbangan (contoh dua peranti serentak).
  Future<void> _duplicateDialog(String activityId) async {
    final edit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Penerima ini baru sahaja menerima sumbangan'),
        content: const Text(
            'Sumbangan lain sudah direkod untuk penerima ini dalam aktiviti ini.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ubah sumbangan itu')),
        ],
      ),
    );
    if (edit != true || !mounted) return;
    try {
      final all = await ref
          .read(aidRepositoryProvider)
          .forRecipient(widget.recipient.id);
      final existing = all.where((r) => r.activityId == activityId).firstOrNull;
      if (!mounted) return;
      if (existing == null) {
        AppSnack.error(context, 'Sumbangan itu tidak dijumpai. Cuba lagi.');
        return;
      }
      // Data skrin kekal; simpan seterusnya mengubah rekod sedia ada.
      setState(() => _record = existing);
    } catch (e) {
      if (mounted) {
        AppSnack.error(
            context, 'Gagal memuatkan sumbangan. ${friendlyError(e)}');
      }
    }
  }

  Future<void> _delete() async {
    final r = _record;
    if (r == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padam sumbangan?'),
        content:
            Text("Sumbangan kepada '${widget.recipient.name}' akan dipadam."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Padam'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done =
        await ref.read(aidActionControllerProvider.notifier).delete(r.id);
    if (!mounted) return;
    if (done) {
      _saved = true;
      AppSnack.success(context, 'Sumbangan dipadam');
      Navigator.of(context).popUntil((x) => x.isFirst);
    } else {
      final err = ref.read(aidActionControllerProvider).error;
      AppSnack.error(context, 'Gagal memadam. ${friendlyError(err)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = ref.watch(aidActionControllerProvider).isLoading;
    final activities = ref.watch(activityListProvider);
    final current = ref.watch(currentActivityProvider).valueOrNull;

    // Aktiviti yang dipaparkan: milik rekod (ubah) atau aktiviti semasa.
    Activity? shown = current;
    if (_isEdit) {
      shown = activities.valueOrNull
          ?.where((a) => a.id == _record!.activityId)
          .firstOrNull;
    }

    String? blocker;
    if (activities.isLoading || activities.hasError) {
      blocker = null;
    } else if (!_isEdit) {
      if (current == null) {
        blocker =
            'Tiada aktiviti semasa. Minta admin menetapkan aktiviti semasa.';
      } else if (current.statusOn() != ActivityStatus.open) {
        blocker = kAidActivityClosedMessage;
      }
    }

    final pkgActivityId = shown?.id;
    final pkgAsync = pkgActivityId == null
        ? null
        : ref.watch(packagesProvider(pkgActivityId));
    final canSave = !busy && blocker == null && shown != null;
    final r = _record;

    return PopScope(
      canPop: _saved || !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final discard = await _confirmDiscard();
        if (discard && mounted) {
          setState(() => _saved = true);
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? 'Ubah sumbangan' : 'Beri sumbangan'),
          actions: [
            if (_isEdit)
              IconButton(
                tooltip: 'Padam sumbangan',
                onPressed: busy ? null : _delete,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Form(
                      key: _formKey,
                      onChanged: () => setState(() => _emptyError = false),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HeaderCard(
                            title: widget.recipient.name,
                            subtitle: [
                              if (widget.recipient.phoneNumber.isNotEmpty)
                                widget.recipient.phoneNumber,
                              shown != null
                                  ? shown.name
                                  : 'Aktiviti belum tersedia',
                            ].join(' | '),
                            icon: Icons.volunteer_activism_outlined,
                          ),
                          if (_isEdit) ...[
                            const SizedBox(height: AppSpace.md),
                            _InfoBanner(
                                message:
                                    'Sudah terima pada ${formatDateBm((r!.givenAt ?? _givenAt).toLocal())}. Anda sedang mengubah sumbangan sedia ada.'),
                          ],
                          if (blocker != null) ...[
                            const SizedBox(height: AppSpace.md),
                            _BlockerBanner(message: blocker),
                          ],
                          if (activities.hasError) ...[
                            const SizedBox(height: AppSpace.md),
                            _BlockerBanner(
                              message:
                                  'Aktiviti tidak dapat dimuatkan. Semak sambungan internet.',
                              onRetry: () =>
                                  ref.invalidate(activityListProvider),
                            ),
                          ],
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Pakej', icon: Icons.inventory_2_outlined),
                          const SizedBox(height: AppSpace.sm),
                          _PackageSection(
                            async: pkgAsync,
                            quantities: _pkgQty,
                            onChanged: (id, q) => setState(() {
                              _pkgQty[id] = q;
                              _emptyError = false;
                            }),
                            onRetry: () {
                              if (pkgActivityId != null) {
                                ref.invalidate(packagesProvider(pkgActivityId));
                              }
                            },
                          ),
                          if (_emptyError) ...[
                            const SizedBox(height: AppSpace.sm),
                            Text('Pilih pakej, tambah item atau isi jumlah RM',
                                style:
                                    TextStyle(color: theme.colorScheme.error)),
                          ],
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Item',
                              icon: Icons.shopping_basket_outlined),
                          const SizedBox(height: AppSpace.sm),
                          for (final i in _items)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpace.sm),
                              child: AppCard(
                                child: _StepRow(
                                  title: i.name,
                                  subtitle: i.unit,
                                  stepper: _Stepper(
                                    label: i.name,
                                    value: i.qty,
                                    min: 1,
                                    onChanged: (q) => setState(() => i.qty = q),
                                    onRemove: () =>
                                        setState(() => _items.remove(i)),
                                  ),
                                ),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _addItem,
                              icon: const Icon(Icons.add),
                              label: const Text('Tambah item'),
                            ),
                          ),
                          const SizedBox(height: AppSpace.xl),
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: ExpansionTile(
                              controller: _detailsCtrl,
                              maintainState: true,
                              initiallyExpanded: _isEdit && _hasDetails,
                              shape: const Border(),
                              collapsedShape: const Border(),
                              leading: const Icon(Icons.tune),
                              title: const Text('Butiran lain (pilihan)'),
                              childrenPadding: const EdgeInsets.fromLTRB(
                                  AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                              children: _detailFields(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Material(
                elevation: 6,
                color: theme.colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: canSave ? () => _save(current) : null,
                      icon: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(busy ? 'Menyimpan...' : 'Simpan'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _detailFields() => [
        TextFormField(
          controller: _amountCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          onFieldSubmitted: (_) => _householdFocus.requestFocus(),
          decoration: const InputDecoration(
            labelText: 'Jumlah (RM)',
            prefixIcon: Icon(Icons.payments_outlined),
          ),
          validator: _validateMoney,
        ),
        const SizedBox(height: AppSpace.md),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Tarikh diberi',
              prefixIcon: Icon(Icons.event_outlined),
            ),
            child: Text(formatDateBm(_givenAt)),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        TextFormField(
          controller: _householdCtrl,
          focusNode: _householdFocus,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          onFieldSubmitted: (_) => _incomeFocus.requestFocus(),
          decoration: const InputDecoration(
            labelText: 'Bilangan isi rumah',
            prefixIcon: Icon(Icons.group_outlined),
          ),
          validator: _validateInt,
        ),
        const SizedBox(height: AppSpace.md),
        TextFormField(
          controller: _incomeCtrl,
          focusNode: _incomeFocus,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          onFieldSubmitted: (_) => _notesFocus.requestFocus(),
          decoration: const InputDecoration(
            labelText: 'Pendapatan bulanan (RM)',
            prefixIcon: Icon(Icons.account_balance_wallet_outlined),
          ),
          validator: _validateMoney,
        ),
        const SizedBox(height: AppSpace.md),
        DropdownButtonFormField<String>(
          initialValue: _housing,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Jenis rumah',
            prefixIcon: Icon(Icons.home_outlined),
          ),
          items: [
            for (final e in kHousingTypes.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => _housing = v),
        ),
        const SizedBox(height: AppSpace.md),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Tag', style: Theme.of(context).textTheme.titleSmall),
        ),
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final e in kAidTags.entries)
                FilterChip(
                  label: Text(e.value),
                  selected: _tags.contains(e.key),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _tags.add(e.key);
                    } else {
                      _tags.remove(e.key);
                    }
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        TextFormField(
          controller: _notesCtrl,
          // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
          autocorrect: false,
          focusNode: _notesFocus,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Catatan (pilihan)',
            alignLabelWithHint: true,
          ),
        ),
      ];
}

class _BlockerBanner extends StatelessWidget {
  const _BlockerBanner({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: scheme.onErrorContainer),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child:
                Text(message, style: TextStyle(color: scheme.onErrorContainer)),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Cuba lagi')),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: scheme.onPrimaryContainer),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(message,
                style: TextStyle(color: scheme.onPrimaryContainer)),
          ),
        ],
      ),
    );
  }
}

/// Senarai pakej aktiviti dengan stepper (0 = tidak dipilih).
class _PackageSection extends StatelessWidget {
  const _PackageSection({
    required this.async,
    required this.quantities,
    required this.onChanged,
    required this.onRetry,
  });
  final AsyncValue<List<AidPackage>>? async;
  final Map<String, int> quantities;
  final void Function(String id, int qty) onChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = async;
    if (a == null || a.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (a.hasError) {
      return _BlockerBanner(
        message: 'Pakej tidak dapat dimuatkan. Semak sambungan internet.',
        onRetry: onRetry,
      );
    }
    final list = a.value ?? const <AidPackage>[];
    if (list.isEmpty) {
      return Text('Aktiviti ini belum ada pakej',
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppCard(
              child: _StepRow(
                title: p.name,
                subtitle: p.items.isNotEmpty ? p.itemsSummary : null,
                stepper: _Stepper(
                  label: p.name,
                  value: (quantities[p.id] ?? 0).toDouble(),
                  min: 0,
                  max: kMaxPackageQuantity.toDouble(),
                  onChanged: (q) => onChanged(p.id, q.round()),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Baris nama + stepper. Teks besar: nama di atas, stepper di bawah.
class _StepRow extends StatelessWidget {
  const _StepRow({required this.title, this.subtitle, required this.stepper});
  final String title;
  final String? subtitle;
  final Widget stepper;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final big = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.15;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
        if (subtitle != null && subtitle!.isNotEmpty)
          Text(subtitle!,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
    if (big) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          Align(alignment: Alignment.centerRight, child: stepper),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: text),
        const SizedBox(width: AppSpace.sm),
        stepper,
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 9999,
    this.onRemove,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  /// Bila ada, ikon buang ditunjukkan (baris item).
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Kurangkan $label',
          onPressed: value - 1 >= min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 36,
          child: Text(formatQty(value),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        IconButton(
          tooltip: 'Tambah $label',
          onPressed: value + 1 <= max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: 'Buang $label',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}

/// Bottom sheet katalog item: carian, ketik item = pilih (kuantiti 1).
class _ItemSheet extends ConsumerStatefulWidget {
  const _ItemSheet({required this.selectedIds});
  final Set<String> selectedIds;

  @override
  ConsumerState<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends ConsumerState<_ItemSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(aidItemsProvider);
    final theme = Theme.of(context);
    final q = _ctrl.text.trim().toLowerCase();
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
              child: TextField(
                controller: _ctrl,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari item...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Katalog tidak dapat dimuatkan.'),
                      TextButton(
                          onPressed: () => ref.invalidate(aidItemsProvider),
                          child: const Text('Cuba lagi')),
                    ],
                  ),
                ),
                data: (all) {
                  final active = all.where((i) => !i.isArchived).toList();
                  if (active.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpace.lg),
                        child: Text(
                            'Belum ada item. Minta admin tambah item dahulu.',
                            textAlign: TextAlign.center),
                      ),
                    );
                  }
                  final list = active
                      .where(
                          (i) => q.isEmpty || i.name.toLowerCase().contains(q))
                      .toList();
                  if (list.isEmpty) {
                    return const Center(child: Text('Tiada padanan'));
                  }
                  return ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, n) {
                      final i = list[n];
                      final chosen = widget.selectedIds.contains(i.id);
                      return ListTile(
                        minVerticalPadding: 12,
                        title: Text(i.name),
                        subtitle: Text(i.unit),
                        trailing: chosen
                            ? Icon(Icons.check_circle,
                                color: theme.colorScheme.primary)
                            : null,
                        onTap: () => Navigator.pop(context, i),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
