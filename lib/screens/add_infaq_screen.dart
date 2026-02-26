import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/app_router.dart';
import '../providers/infaq_providers.dart';

class AddInfaqScreen extends ConsumerStatefulWidget {
  const AddInfaqScreen({super.key});

  @override
  ConsumerState<AddInfaqScreen> createState() => _AddInfaqScreenState();
}

class _AddInfaqScreenState extends ConsumerState<AddInfaqScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _remarkCtrl = TextEditingController();

  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _addressFocus = FocusNode();
  final _remarkFocus = FocusNode();

  double? _lat;
  double? _lng;
  bool _loadingLocation = true;
  String? _locationHint;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _remarkCtrl.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();
    _remarkFocus.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _initLocation() async {
    final loc = ref.read(locationServiceProvider);

    setState(() {
      _loadingLocation = true;
      _locationHint = 'Getting GPS coordinates...';
    });

    try {
      final enabled = await loc.ensureServiceEnabled();
      if (!enabled) {
        setState(() {
          _loadingLocation = false;
          _locationHint = 'GPS is disabled. Please enable Location Services.';
        });
        _snack('GPS is disabled. Please enable Location Services.');
        return;
      }

      final perm = await loc.ensurePermission();
      if (perm == LocationPermission.denied) {
        setState(() {
          _loadingLocation = false;
          _locationHint = 'Location permission denied.';
        });
        _snack('Location permission denied.');
        return;
      }

      if (perm == LocationPermission.deniedForever) {
        setState(() {
          _loadingLocation = false;
          _locationHint = 'Permission denied forever. Enable it in Settings.';
        });
        _snack('Location permission denied forever. Enable it in Settings.');
        return;
      }

      final pos = await loc.getCurrentPosition();
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _loadingLocation = false;
        _locationHint = 'Location updated';
      });
    } catch (e) {
      setState(() {
        _loadingLocation = false;
        _locationHint = 'Failed to get location.';
      });
      _snack('Failed to get location: $e');
    }
  }

  String? _validatePhone(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Phone number is required';
    final ok = RegExp(r'^[0-9+\-\s]{8,20}$').hasMatch(s);
    if (!ok) return 'Please enter a valid phone number';
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_lat == null || _lng == null) {
      _snack('Location not ready yet. Try refresh location.');
      return;
    }

    final controller = ref.read(infaqActionControllerProvider.notifier);

    final created = await controller.add(
      name: _nameCtrl.text.trim(),
      phoneNumber: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      remark: _remarkCtrl.text.trim().isEmpty ? null : _remarkCtrl.text.trim(),
      latitude: _lat!,
      longitude: _lng!,
    );

    if (!mounted) return;

    if (created != null) {
      _snack('Saved successfully ✅');
      Navigator.pushReplacementNamed(context, AppRoutes.list);
    } else {
      final err = ref.read(infaqActionControllerProvider).error;
      _snack('Failed to save: $err');
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(infaqActionControllerProvider);
    final isSaving = actionState.isLoading;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Infaq'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Refresh Location',
            onPressed: isSaving ? null : _initLocation,
            icon: const Icon(Icons.my_location),
          )
        ],
      ),
      body: AbsorbPointer(
        absorbing: isSaving,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HeaderCard(
                  title: 'New Record',
                  subtitle:
                      'Fill in details and we’ll tag it with your current location.',
                  icon: Icons.volunteer_activism,
                ),
                const SizedBox(height: 14),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      _SectionTitle(
                        title: 'Personal Info',
                        icon: Icons.person_outline,
                      ),
                      const SizedBox(height: 10),
                      _GlassCard(
                        child: Column(
                          children: [
                            TextFormField(
                              controller: _nameCtrl,
                              focusNode: _nameFocus,
                              textInputAction: TextInputAction.next,
                              onFieldSubmitted: (_) => FocusScope.of(context)
                                  .requestFocus(_phoneFocus),
                              decoration: const InputDecoration(
                                labelText: 'Name',
                                hintText: 'e.g. Abdul Zamin bin Abdul Kadir',
                                prefixIcon: Icon(Icons.badge_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Name is required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phoneCtrl,
                              focusNode: _phoneFocus,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              onFieldSubmitted: (_) => FocusScope.of(context)
                                  .requestFocus(_addressFocus),
                              decoration: const InputDecoration(
                                labelText: 'Phone Number',
                                hintText: 'e.g. 012-3456789',
                                prefixIcon: Icon(Icons.phone_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: _validatePhone,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SectionTitle(
                        title: 'Address',
                        icon: Icons.home_outlined,
                      ),
                      const SizedBox(height: 10),
                      _GlassCard(
                        child: TextFormField(
                          controller: _addressCtrl,
                          focusNode: _addressFocus,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          minLines: 2,
                          maxLines: null, // auto expand
                          decoration: const InputDecoration(
                            labelText: 'Home Address',
                            prefixIcon: Icon(Icons.location_city_outlined),
                            border: OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SectionTitle(
                        title: 'Remark',
                        icon: Icons.notes_outlined,
                      ),
                      const SizedBox(height: 10),
                      _GlassCard(
                        child: TextFormField(
                          controller: _remarkCtrl,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          minLines: 2,
                          maxLines: null, // allow unlimited lines
                          decoration: const InputDecoration(
                            labelText: 'Remark',
                            hintText:
                                'Contoh: Bil. isi rumah\nPendapatan bulanan \nStatus kediaman',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SectionTitle(
                        title: 'Current Location',
                        icon: Icons.my_location_outlined,
                        trailing: _loadingLocation
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                Icons.check_circle,
                                color: theme.colorScheme.primary,
                              ),
                      ),
                      const SizedBox(height: 10),
                      _GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _InfoChip(
                                  icon: Icons.north,
                                  label: _lat == null
                                      ? 'Lat: -'
                                      : 'Lat: ${_lat!.toStringAsFixed(6)}',
                                ),
                                _InfoChip(
                                  icon: Icons.east,
                                  label: _lng == null
                                      ? 'Lng: -'
                                      : 'Lng: ${_lng!.toStringAsFixed(6)}',
                                ),
                                if (_locationHint != null)
                                  _InfoChip(
                                    icon: Icons.info_outline,
                                    label: _locationHint!,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: isSaving ? null : _save,
                                    icon: isSaving
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(Icons.save_outlined),
                                    label: Text(
                                        isSaving ? 'Saving...' : 'Save Record'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton.icon(
                                  onPressed: isSaving ? null : _initLocation,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Refresh'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Tip: Make sure GPS is enabled and permission is allowed for best accuracy.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primaryContainer,
            theme.colorScheme.secondaryContainer,
          ],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: theme.colorScheme.onPrimaryContainer.withOpacity(.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.icon,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withOpacity(.55),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: child,
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}
