import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/app_spacing.dart';
import '../core/duplicate_check.dart';
import '../core/friendly_error.dart';
import '../core/location_helper.dart';
import '../models/recipient.dart';
import '../providers/recipient_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/mini_map.dart';
import '../widgets/section_widgets.dart';

/// Borang penerima: Penerima baru (initial == null) atau Ubah. Selepas simpan
/// penerima baru, terus ke borang bantuan.
class RecipientFormScreen extends ConsumerStatefulWidget {
  const RecipientFormScreen({super.key, this.initial, this.prefill});
  final Recipient? initial;

  /// Teks carian untuk diisi awal (nama, atau telefon jika semua digit).
  final String? prefill;

  @override
  ConsumerState<RecipientFormScreen> createState() =>
      _RecipientFormScreenState();
}

class _RecipientFormScreenState extends ConsumerState<RecipientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;

  final _phoneFocus = FocusNode();
  final _addressFocus = FocusNode();

  double? _lat;
  double? _lng;
  bool _loadingLocation = false;
  String? _locationHint;
  bool _needsSettings = false;
  bool _saved = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    final pre = widget.prefill?.trim() ?? '';
    final preIsPhone = RegExp(r'^[0-9+\s\-]+$').hasMatch(pre);
    _nameCtrl = TextEditingController(
        text: i?.name ?? (pre.isNotEmpty && !preIsPhone ? pre : ''));
    _phoneCtrl =
        TextEditingController(text: i?.phoneNumber ?? (preIsPhone ? pre : ''));
    _addressCtrl = TextEditingController(text: i?.address ?? '');
    _lat = i?.latitude;
    _lng = i?.longitude;
    // Rekod baharu: ambil lokasi automatik. Ubah: kekalkan lokasi sedia ada
    // sehingga pengguna memilih "Guna lokasi semasa".
    if (!_isEdit) _useCurrentLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  bool get _dirty {
    final i = widget.initial;
    if (i == null) {
      return _nameCtrl.text.trim().isNotEmpty ||
          _phoneCtrl.text.trim().isNotEmpty ||
          _addressCtrl.text.trim().isNotEmpty;
    }
    return _nameCtrl.text.trim() != i.name.trim() ||
        _phoneCtrl.text.trim() != i.phoneNumber.trim() ||
        _addressCtrl.text.trim() != i.address.trim() ||
        _lat != i.latitude ||
        _lng != i.longitude;
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _loadingLocation = true;
      _locationHint = 'Mendapatkan koordinat GPS...';
      _needsSettings = false;
    });
    final res = await locateUser(ref.read(locationServiceProvider));
    if (!mounted) return;
    setState(() {
      _loadingLocation = false;
      _needsSettings = res.needsSettings;
      if (res.position != null) {
        _lat = res.position!.latitude;
        _lng = res.position!.longitude;
        _locationHint = 'Lokasi dikemas kini';
      } else {
        _locationHint = res.error;
      }
    });
    if (res.error != null) AppSnack.error(context, res.error!);
  }

  String? _validatePhone(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Nombor telefon diperlukan';
    if (!RegExp(r'^[0-9+\-\s]{8,20}$').hasMatch(s)) {
      return 'Sila masukkan nombor telefon yang sah';
    }
    return null;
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

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_lat == null || _lng == null) {
      AppSnack.error(context, 'Lokasi belum sedia. Cuba muat semula lokasi.');
      return;
    }

    final controller = ref.read(recipientActionControllerProvider.notifier);
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final address = _addressCtrl.text.trim();

    if (!_isEdit) {
      final existing = await _checkDuplicates(name, phone);
      if (!mounted) return;
      if (existing == _cancelSave) return;
      if (existing is Recipient) {
        _saved = true;
        Navigator.pop(context, existing);
        return;
      }
    }

    final Recipient? result;
    if (_isEdit) {
      result = await controller.update(widget.initial!.copyWith(
        name: name,
        phoneNumber: phone,
        address: address,
        latitude: _lat!,
        longitude: _lng!,
      ));
    } else {
      result = await controller.add(
        name: name,
        phoneNumber: phone,
        address: address,
        latitude: _lat!,
        longitude: _lng!,
      );
    }
    if (!mounted) return;

    if (result != null) {
      _saved = true;
      if (_isEdit) {
        AppSnack.success(context, 'Berjaya dikemas kini');
        Navigator.pop(context);
      } else {
        AppSnack.success(context, 'Penerima disimpan');
        Navigator.pop(context, result);
      }
    } else {
      final err = ref.read(recipientActionControllerProvider).error;
      AppSnack.error(
        context,
        '${_isEdit ? 'Gagal mengemas kini.' : 'Gagal menyimpan.'} ${friendlyError(err)}',
      );
    }
  }

  static const Object _cancelSave = Object();

  /// Pulang null (teruskan simpan), [Recipient] (guna sedia ada) atau
  /// [_cancelSave] (pengguna menutup dialog).
  Future<Object?> _checkDuplicates(String name, String phone) async {
    List<Recipient> all;
    try {
      all = await ref.read(recipientListProvider.future);
    } catch (_) {
      return null; // Tidak dapat semak: jangan sekat penyimpanan.
    }
    final similar = findSimilarRecipients(
      all,
      name: name,
      phone: phone,
      lat: _lat,
      lng: _lng,
    );
    if (similar.isEmpty || !mounted) return null;

    final choice = await showDialog<Object>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.people_outline),
        title: const Text('Mungkin sudah wujud'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Penerima berikut nampak serupa (nama, telefon atau lokasi). Pilih untuk guna yang sedia ada.'),
              const SizedBox(height: AppSpace.sm),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in similar.take(5))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(r.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          r.phoneNumber.isEmpty ? r.address : r.phoneNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: TextButton(
                          onPressed: () => Navigator.pop(ctx, r),
                          child: const Text('Guna sedia ada'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _cancelSave),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Teruskan'),
          ),
        ],
      ),
    );
    if (choice == null) return _cancelSave;
    if (choice == true) return null;
    return choice;
  }

  Future<void> _delete() async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
        title: const Text('Padam penerima ini?'),
        content: const Text(
            'Semua sejarah bantuan penerima ini turut dipadam. Tindakan ini tidak boleh dibatalkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Padam'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final ok = await ref
        .read(recipientActionControllerProvider.notifier)
        .delete(widget.initial!.id);
    if (!mounted) return;
    if (ok) {
      _saved = true;
      AppSnack.success(context, 'Berjaya dipadam');
      Navigator.pop(context);
    } else {
      final err = ref.read(recipientActionControllerProvider).error;
      AppSnack.error(context, 'Gagal memadam. ${friendlyError(err)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(recipientActionControllerProvider).isLoading;
    final theme = Theme.of(context);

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
          title: Text(_isEdit ? 'Ubah Penerima' : 'Penerima baru'),
          actions: [
            if (_isEdit)
              IconButton(
                tooltip: 'Padam penerima',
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
                      onChanged: () => setState(() {}),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionTitle(
                              title: 'Maklumat Peribadi',
                              icon: Icons.person_outline),
                          const SizedBox(height: AppSpace.sm),
                          TextFormField(
                            controller: _nameCtrl,
                            // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
                            autocorrect: false,
                            autofocus: !_isEdit,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                            decoration: const InputDecoration(
                              labelText: 'Nama',
                              hintText: 'cth. Abdul Zamin bin Abdul Kadir',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Nama diperlukan'
                                : null,
                          ),
                          const SizedBox(height: AppSpace.md),
                          TextFormField(
                            controller: _phoneCtrl,
                            focusNode: _phoneFocus,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9+\-\s]')),
                              LengthLimitingTextInputFormatter(20),
                            ],
                            onFieldSubmitted: (_) =>
                                _addressFocus.requestFocus(),
                            decoration: const InputDecoration(
                              labelText: 'Nombor Telefon',
                              hintText: 'cth. 012-3456789',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: _validatePhone,
                          ),
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Alamat', icon: Icons.home_outlined),
                          const SizedBox(height: AppSpace.sm),
                          TextFormField(
                            controller: _addressCtrl,
                            // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
                            autocorrect: false,
                            focusNode: _addressFocus,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.done,
                            textCapitalization: TextCapitalization.words,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Alamat Rumah',
                              prefixIcon: Icon(Icons.location_city_outlined),
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xl),
                          SectionTitle(
                            title: 'Lokasi',
                            icon: Icons.my_location_outlined,
                            trailing: _loadingLocation
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : null,
                          ),
                          const SizedBox(height: AppSpace.sm),
                          if (_lat != null && _lng != null)
                            MiniMap(latitude: _lat!, longitude: _lng!)
                          else
                            Container(
                              height: 120,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest
                                    .withValues(alpha: .45),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.lg),
                              ),
                              child: const Text('Lokasi belum diperoleh'),
                            ),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.sm,
                            children: [
                              InfoChip(
                                icon: Icons.north,
                                label: _lat == null
                                    ? 'Lat: -'
                                    : 'Lat: ${_lat!.toStringAsFixed(6)}',
                              ),
                              InfoChip(
                                icon: Icons.east,
                                label: _lng == null
                                    ? 'Lng: -'
                                    : 'Lng: ${_lng!.toStringAsFixed(6)}',
                              ),
                              if (_locationHint != null)
                                InfoChip(
                                  icon: Icons.info_outline,
                                  label: _locationHint!,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.sm,
                            children: [
                              OutlinedButton.icon(
                                onPressed: (busy || _loadingLocation)
                                    ? null
                                    : _useCurrentLocation,
                                icon: const Icon(Icons.my_location),
                                label: const Text('Guna lokasi semasa'),
                              ),
                              if (_needsSettings)
                                TextButton.icon(
                                  onPressed: Geolocator.openAppSettings,
                                  icon: const Icon(Icons.settings_outlined),
                                  label: const Text('Buka Tetapan'),
                                ),
                            ],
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
                      onPressed: busy ? null : _save,
                      icon: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(busy
                          ? 'Menyimpan...'
                          : (_isEdit
                              ? 'Simpan Perubahan'
                              : 'Simpan dan Teruskan')),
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
