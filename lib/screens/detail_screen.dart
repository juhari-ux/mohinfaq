import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../core/relative_time.dart';
import '../models/infaq.dart';
import '../providers/infaq_providers.dart';
import '../widgets/app_snack.dart';
import '../widgets/mini_map.dart';
import '../widgets/section_widgets.dart';

/// Butiran rekod. Awam, tidak perlu login.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.infaq});
  final Infaq infaq;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  bool _popping = false;

  Future<void> _open(Uri uri, String failMessage) async {
    bool ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok && mounted) AppSnack.error(context, failMessage);
  }

  Future<void> _call(Infaq i) {
    final number = i.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    return _open(Uri(scheme: 'tel', path: number),
        'Tidak dapat membuka aplikasi telefon.');
  }

  Future<void> _directions(Infaq i) {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${i.latitude},${i.longitude}',
    });
    return _open(uri, 'Tidak dapat membuka aplikasi peta.');
  }

  Future<void> _copyAddress(Infaq i) async {
    await Clipboard.setData(ClipboardData(text: i.address));
    if (mounted) AppSnack.success(context, 'Alamat disalin');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final list = ref.watch(infaqListProvider).valueOrNull;
    Infaq infaq = widget.infaq;
    if (list != null) {
      final match = list.where((e) => e.id == widget.infaq.id);
      if (match.isEmpty) {
        // Rekod telah dipadam: tutup skrin ini.
        if (!_popping) {
          _popping = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          });
        }
      } else {
        infaq = match.first;
      }
    }

    final muted = theme.colorScheme.onSurfaceVariant;
    final remark = infaq.remark?.trim() ?? '';
    final hasPhone = infaq.phoneNumber.trim().isNotEmpty;
    final hasAddress = infaq.address.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Butiran Rekod')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.lg),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  child: Text(
                    infaq.name.trim().isEmpty
                        ? '?'
                        : infaq.name.trim().characters.first.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(infaq.name,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      Text(
                        'Ditambah ${relativeTimeBm(infaq.createdAt)} '
                        '(${formatDateBm(infaq.createdAt)})',
                        style:
                            theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Telefon',
                    value: hasPhone ? infaq.phoneNumber : '-',
                  ),
                  const Divider(height: AppSpace.xl),
                  _InfoRow(
                    icon: Icons.home_outlined,
                    label: 'Alamat',
                    value: hasAddress ? infaq.address : '-',
                  ),
                  const Divider(height: AppSpace.xl),
                  _InfoRow(
                    icon: Icons.notes_outlined,
                    label: 'Catatan',
                    value: remark.isEmpty ? '-' : remark,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            const SectionTitle(title: 'Lokasi', icon: Icons.place_outlined),
            const SizedBox(height: AppSpace.sm),
            MiniMap(
              latitude: infaq.latitude,
              longitude: infaq.longitude,
              height: 180,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              '${infaq.latitude.toStringAsFixed(6)}, '
              '${infaq.longitude.toStringAsFixed(6)}',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    icon: Icons.call_outlined,
                    label: 'Panggil',
                    onPressed: hasPhone ? () => _call(infaq) : null,
                    kind: _ActionKind.filled,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _ActionButton(
                    icon: Icons.directions_outlined,
                    label: 'Arah',
                    onPressed: () => _directions(infaq),
                    kind: _ActionKind.tonal,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _ActionButton(
                    icon: Icons.copy_outlined,
                    label: 'Salin',
                    onPressed: hasAddress ? () => _copyAddress(infaq) : null,
                    kind: _ActionKind.outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(
                context,
                AppRoutes.edit,
                arguments: infaq,
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Ubah'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 2),
              SelectableText(value, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}

enum _ActionKind { filled, tonal, outlined }

/// Butang tindakan seragam: ikon di atas label, lebar sama dalam satu baris.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.kind,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final _ActionKind kind;

  @override
  Widget build(BuildContext context) {
    const style = ButtonStyle(
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.md),
      ),
      minimumSize: WidgetStatePropertyAll(Size(0, 64)),
    );
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon),
        const SizedBox(height: AppSpace.xs),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
    switch (kind) {
      case _ActionKind.filled:
        return FilledButton(onPressed: onPressed, style: style, child: child);
      case _ActionKind.tonal:
        return FilledButton(
          onPressed: onPressed,
          style: style.merge(FilledButton.styleFrom(
            backgroundColor: AppColors.gold,
            foregroundColor: AppColors.text,
          )),
          child: child,
        );
      case _ActionKind.outlined:
        return OutlinedButton(onPressed: onPressed, style: style, child: child);
    }
  }
}
