import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_spacing.dart';
import '../core/friendly_error.dart';
import '../core/relative_time.dart';
import '../models/activity.dart';
import '../providers/activity_providers.dart';
import '../widgets/app_snack.dart';

/// Cipta atau ubah aktiviti (admin sahaja).
class ActivityFormScreen extends ConsumerStatefulWidget {
  const ActivityFormScreen({super.key, this.initial});
  final Activity? initial;

  @override
  ConsumerState<ActivityFormScreen> createState() => _ActivityFormScreenState();
}

class _ActivityFormScreenState extends ConsumerState<ActivityFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _notesCtrl;
  DateTime? _startsOn;
  DateTime? _endsOn;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final a = widget.initial;
    _nameCtrl = TextEditingController(text: a?.name ?? '');
    _notesCtrl = TextEditingController(text: a?.notes ?? '');
    _startsOn = a?.startsOn;
    _endsOn = a?.endsOn;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final initial = (start ? _startsOn : _endsOn) ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    setState(() => start ? _startsOn = d : _endsOn = d);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_startsOn != null && _endsOn != null && _endsOn!.isBefore(_startsOn!)) {
      AppSnack.error(context, 'Tarikh tamat mesti selepas tarikh mula.');
      return;
    }
    final c = ref.read(activityActionControllerProvider.notifier);
    final base = widget.initial ?? const Activity(id: '', name: '');
    final activity = base.copyWith(
      name: _nameCtrl.text.trim(),
      startsOn: _startsOn,
      endsOn: _endsOn,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );
    final result =
        _isEdit ? await c.update(activity) : await c.create(activity);
    if (!mounted) return;
    if (result != null) {
      AppSnack.success(
          context, _isEdit ? 'Aktiviti dikemas kini' : 'Aktiviti dicipta');
      Navigator.pop(context);
    } else {
      AppSnack.error(context,
          friendlyError(ref.read(activityActionControllerProvider).error));
    }
  }

  Widget _dateField(String label, DateTime? value, bool start) {
    return InkWell(
      onTap: () => _pick(start),
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.event_outlined),
          suffixIcon: value == null
              ? null
              : IconButton(
                  tooltip: 'Kosongkan tarikh',
                  icon: const Icon(Icons.close),
                  onPressed: () =>
                      setState(() => start ? _startsOn = null : _endsOn = null),
                ),
        ),
        child: Text(value == null ? '-' : formatDateBm(value)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(activityActionControllerProvider).isLoading;
    return Scaffold(
      appBar:
          AppBar(title: Text(_isEdit ? 'Ubah Aktiviti' : 'Aktiviti Baharu')),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
                    autocorrect: false,
                    autofocus: !_isEdit,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama aktiviti',
                      hintText: 'cth. Bantuan Ramadan 2027',
                      prefixIcon: Icon(Icons.event_note_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama aktiviti diperlukan'
                        : null,
                  ),
                  const SizedBox(height: AppSpace.md),
                  _dateField('Tarikh mula', _startsOn, true),
                  const SizedBox(height: AppSpace.md),
                  _dateField('Tarikh tamat', _endsOn, false),
                  const SizedBox(height: AppSpace.md),
                  TextFormField(
                    controller: _notesCtrl,
                    // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
                    autocorrect: false,
                    keyboardType: TextInputType.multiline,
                    minLines: 2,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (pilihan)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  FilledButton.icon(
                    onPressed: busy ? null : _save,
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(busy ? 'Menyimpan...' : 'Simpan'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
