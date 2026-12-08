import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/app_spacing.dart';
import '../core/friendly_error.dart';
import '../core/location_helper.dart';
import '../models/infaq.dart';
import '../providers/infaq_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/mini_map.dart';
import '../widgets/section_widgets.dart';

/// Borang tunggal untuk Tambah (initial == null) dan Ubah.
class InfaqFormScreen extends ConsumerStatefulWidget {
  const InfaqFormScreen({super.key, this.initial});
  final Infaq? initial;

  @override
  ConsumerState<InfaqFormScreen> createState() => _InfaqFormScreenState();
}

class _InfaqFormScreenState extends ConsumerState<InfaqFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _remarkCtrl;

  final _phoneFocus = FocusNode();
  final _addressFocus = FocusNode();
  final _remarkFocus = FocusNode();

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
    _nameCtrl = TextEditingController(text: i?.name ?? '');
    _phoneCtrl = TextEditingController(text: i?.phoneNumber ?? '');
    _addressCtrl = TextEditingController(text: i?.address ?? '');
    _remarkCtrl = TextEditingController(text: i?.remark ?? '');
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
    _remarkCtrl.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();
    _remarkFocus.dispose();
    super.dispose();
  }

  bool get _dirty {
    final i = widget.initial;
    if (i == null) {
      return _nameCtrl.text.trim().isNotEmpty ||
          _phoneCtrl.text.trim().isNotEmpty ||
          _addressCtrl.text.trim().isNotEmpty ||
          _remarkCtrl.text.trim().isNotEmpty;
    }
    return _nameCtrl.text.trim() != i.name.trim() ||
        _phoneCtrl.text.trim() != i.phoneNumber.trim() ||
        _addressCtrl.text.trim() != i.address.trim() ||
        _remarkCtrl.text.trim() != (i.remark ?? '').trim() ||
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

    final controller = ref.read(infaqActionControllerProvider.notifier);
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final address = _addressCtrl.text.trim();
    final remark =
        _remarkCtrl.text.trim().isEmpty ? null : _remarkCtrl.text.trim();

    final Infaq? result;
    if (_isEdit) {
      result = await controller.update(widget.initial!.copyWith(
        name: name,
        phoneNumber: phone,
        address: address,
        remark: remark,
        latitude: _lat!,
        longitude: _lng!,
      ));
    } else {
      result = await controller.add(
        name: name,
        phoneNumber: phone,
        address: address,
        remark: remark,
        latitude: _lat!,
        longitude: _lng!,
      );
    }
    if (!mounted) return;

    if (result != null) {
      _saved = true;
      AppSnack.success(
          context, _isEdit ? 'Berjaya dikemas kini' : 'Berjaya disimpan');
      Navigator.pop(context);
    } else {
      final err = ref.read(infaqActionControllerProvider).error;
      AppSnack.error(
        context,
        '${_isEdit ? 'Gagal mengemas kini.' : 'Gagal menyimpan.'} ${friendlyError(err)}',
      );
    }
  }

  Future<void> _delete() async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
        title: const Text('Padam rekod ini?'),
        content: const Text('Tindakan ini tidak boleh dibatalkan.'),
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
        .read(infaqActionControllerProvider.notifier)
        .delete(widget.initial!.id);
    if (!mounted) return;
    if (ok) {
      _saved = true;
      AppSnack.success(context, 'Berjaya dipadam');
      Navigator.pop(context);
    } else {
      final err = ref.read(infaqActionControllerProvider).error;
      AppSnack.error(context, 'Gagal memadam. ${friendlyError(err)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(infaqActionControllerProvider).isLoading;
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
          title: Text(_isEdit ? 'Ubah Infaq' : 'Tambah Infaq'),
          actions: [
            if (_isEdit)
              IconButton(
                tooltip: 'Padam rekod',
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
                            focusNode: _addressFocus,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            minLines: 2,
                            maxLines: 4,
                            onFieldSubmitted: (_) =>
                                _remarkFocus.requestFocus(),
                            decoration: const InputDecoration(
                              labelText: 'Alamat Rumah',
                              prefixIcon: Icon(Icons.location_city_outlined),
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xl),
                          const SectionTitle(
                              title: 'Catatan', icon: Icons.notes_outlined),
                          const SizedBox(height: AppSpace.sm),
                          TextFormField(
                            controller: _remarkCtrl,
                            focusNode: _remarkFocus,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            minLines: 2,
                            maxLines: 5,
                            decoration: const InputDecoration(
                              labelText: 'Catatan (pilihan)',
                              hintText:
                                  'Contoh: bilangan isi rumah, pendapatan bulanan, status kediaman',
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
                          : (_isEdit ? 'Simpan Perubahan' : 'Simpan Rekod')),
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
