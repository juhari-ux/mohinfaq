import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/friendly_error.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../models/aid_record.dart';
import '../models/recipient.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/section_widgets.dart';

/// Borang bantuan: tambah ([record] == null) atau ubah. Aktiviti semasa
/// dipaparkan, tidak dipilih.
class AidFormScreen extends ConsumerStatefulWidget {
  const AidFormScreen({super.key, required this.recipient, this.record});
  final Recipient recipient;
  final AidRecord? record;

  @override
  ConsumerState<AidFormScreen> createState() => _AidFormScreenState();
}

class _AidFormScreenState extends ConsumerState<AidFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _householdCtrl;
  late final TextEditingController _incomeCtrl;
  late final TextEditingController _notesCtrl;
  final _householdFocus = FocusNode();
  final _incomeFocus = FocusNode();
  final _notesFocus = FocusNode();

  String? _aidType;
  String? _housing;
  late Set<String> _tags;
  late DateTime _givenAt;
  bool _saved = false;

  bool get _isEdit => widget.record != null;

  String _num(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _amountCtrl = TextEditingController(text: _num(r?.amountRm));
    _householdCtrl =
        TextEditingController(text: r?.householdSize?.toString() ?? '');
    _incomeCtrl = TextEditingController(text: _num(r?.monthlyIncomeRm));
    _notesCtrl = TextEditingController(text: r?.notes ?? '');
    _aidType = r?.aidType ?? (_isEdit ? null : 'tunai');
    _housing = r?.housing;
    _tags = {...?r?.tags};
    _givenAt = r?.givenAt?.toLocal() ?? DateTime.now();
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

  bool get _dirty {
    final r = widget.record;
    if (r == null) {
      return _amountCtrl.text.trim().isNotEmpty ||
          _householdCtrl.text.trim().isNotEmpty ||
          _incomeCtrl.text.trim().isNotEmpty ||
          _notesCtrl.text.trim().isNotEmpty ||
          _tags.isNotEmpty ||
          _housing != null ||
          _aidType != 'tunai';
    }
    return _amountCtrl.text.trim() != _num(r.amountRm) ||
        _householdCtrl.text.trim() != (r.householdSize?.toString() ?? '') ||
        _incomeCtrl.text.trim() != _num(r.monthlyIncomeRm) ||
        _notesCtrl.text.trim() != (r.notes ?? '').trim() ||
        _aidType != r.aidType ||
        _housing != r.housing ||
        _tags.length != r.tags.length ||
        !_tags.containsAll(r.tags);
  }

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

  Future<void> _save(Activity? activity) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final activityId = widget.record?.activityId ?? activity?.id;
    if (activityId == null) return;

    final base = widget.record;
    final record = AidRecord(
      id: base?.id ?? '',
      activityId: activityId,
      recipientId: widget.recipient.id,
      aidType: _aidType,
      amountRm: _parseMoney(_amountCtrl.text),
      householdSize: int.tryParse(_householdCtrl.text.trim()),
      monthlyIncomeRm: _parseMoney(_incomeCtrl.text),
      housing: _housing,
      tags: _tags.toList(),
      notes: _notesCtrl.text,
      givenAt: _givenAt,
    );

    final c = ref.read(aidActionControllerProvider.notifier);
    final result = _isEdit ? await c.update(record) : await c.insert(record);
    if (!mounted) return;
    if (result != null) {
      _saved = true;
      AppSnack.success(
          context, _isEdit ? 'Bantuan dikemas kini' : 'Bantuan direkodkan');
      Navigator.pop(context);
    } else {
      final err = ref.read(aidActionControllerProvider).error;
      AppSnack.error(context, friendlyError(err));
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
          ?.where((a) => a.id == widget.record!.activityId)
          .firstOrNull;
    }

    String? blocker;
    if (activities.isLoading || activities.hasError) {
      blocker = null;
    } else if (!_isEdit) {
      if (current == null) {
        blocker =
            'Tiada aktiviti semasa. Minta admin menetapkan aktiviti semasa sebelum merekod bantuan.';
      } else {
        final history = ref.watch(aidHistoryProvider(widget.recipient.id));
        final already =
            history.valueOrNull?.any((r) => r.activityId == current.id) ??
                false;
        if (already) {
          blocker =
              '${widget.recipient.name} sudah menerima bantuan dalam ${current.name}. Seorang penerima hanya boleh menerima sekali bagi setiap aktiviti.';
        }
      }
    }

    final canSave = !busy && blocker == null && shown != null;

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
          title: Text(_isEdit ? 'Ubah Bantuan' : 'Rekod Bantuan'),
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
                      onChanged: () => setState(() {}),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          HeaderCard(
                            title: widget.recipient.name,
                            subtitle: shown != null
                                ? 'Aktiviti: ${shown.name}'
                                : 'Aktiviti belum tersedia',
                            icon: Icons.volunteer_activism_outlined,
                          ),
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
                              title: 'Bantuan',
                              icon: Icons.volunteer_activism_outlined),
                          const SizedBox(height: AppSpace.sm),
                          DropdownButtonFormField<String>(
                            initialValue: _aidType,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Jenis bantuan',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                            items: [
                              for (final e in kAidTypes.entries)
                                DropdownMenuItem(
                                    value: e.key, child: Text(e.value)),
                            ],
                            onChanged: (v) => setState(() => _aidType = v),
                          ),
                          const SizedBox(height: AppSpace.md),
                          TextFormField(
                            controller: _amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]')),
                            ],
                            onFieldSubmitted: (_) =>
                                _householdFocus.requestFocus(),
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
                                labelText: 'Tarikh bantuan',
                                prefixIcon: Icon(Icons.event_outlined),
                              ),
                              child: Text(formatDateBm(_givenAt)),
                            ),
                          ),
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Maklumat Isi Rumah',
                              icon: Icons.groups_outlined),
                          const SizedBox(height: AppSpace.sm),
                          TextFormField(
                            controller: _householdCtrl,
                            focusNode: _householdFocus,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(2),
                            ],
                            onFieldSubmitted: (_) =>
                                _incomeFocus.requestFocus(),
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
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]')),
                            ],
                            onFieldSubmitted: (_) => _notesFocus.requestFocus(),
                            decoration: const InputDecoration(
                              labelText: 'Pendapatan bulanan (RM)',
                              prefixIcon:
                                  Icon(Icons.account_balance_wallet_outlined),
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
                                DropdownMenuItem(
                                    value: e.key, child: Text(e.value)),
                            ],
                            onChanged: (v) => setState(() => _housing = v),
                          ),
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Tag', icon: Icons.label_outline),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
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
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Catatan', icon: Icons.notes_outlined),
                          const SizedBox(height: AppSpace.sm),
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
                      label: Text(busy
                          ? 'Menyimpan...'
                          : (_isEdit ? 'Simpan Perubahan' : 'Simpan Bantuan')),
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
