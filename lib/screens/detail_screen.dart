import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../core/relative_time.dart';
import '../models/recipient.dart';
import '../models/aid_record.dart';
import '../providers/activity_providers.dart';
import '../providers/aid_providers.dart';
import '../providers/aid_status_providers.dart';
import '../providers/recipient_providers.dart';
import '../core/friendly_error.dart';
import '../widgets/recipient_card.dart';
import '../widgets/app_snack.dart';
import '../widgets/mini_map.dart';
import '../widgets/section_widgets.dart';

/// Butiran penerima. Awam; sejarah bantuan hanya untuk editor/admin.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.recipient});
  final Recipient recipient;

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

  Future<void> _call(Recipient i) {
    final number = i.phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    return _open(Uri(scheme: 'tel', path: number),
        'Tidak dapat membuka aplikasi telefon.');
  }

  Future<void> _directions(Recipient i) {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${i.latitude},${i.longitude}',
    });
    return _open(uri, 'Tidak dapat membuka aplikasi peta.');
  }

  Future<void> _copyAddress(Recipient i) async {
    await Clipboard.setData(ClipboardData(text: i.address));
    if (mounted) AppSnack.success(context, 'Alamat disalin');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final list = ref.watch(recipientListProvider).valueOrNull;
    Recipient recipient = widget.recipient;
    if (list != null) {
      final match = list.where((e) => e.id == widget.recipient.id);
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
        recipient = match.first;
      }
    }

    final canEdit = ref.watch(canEditProvider);
    final muted = theme.colorScheme.onSurfaceVariant;
    final hasPhone = recipient.phoneNumber.trim().isNotEmpty;
    final hasAddress = recipient.address.trim().isNotEmpty;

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
                    recipient.name.trim().isEmpty
                        ? '?'
                        : recipient.name.trim().characters.first.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(recipient.name,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      Text(
                        'Ditambah ${relativeTimeBm(recipient.createdAt)} '
                        '(${formatDateBm(recipient.createdAt)})',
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
                    value: hasPhone ? recipient.phoneNumber : '-',
                  ),
                  const Divider(height: AppSpace.xl),
                  _InfoRow(
                    icon: Icons.home_outlined,
                    label: 'Alamat',
                    value: hasAddress ? recipient.address : '-',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            const SectionTitle(title: 'Lokasi', icon: Icons.place_outlined),
            const SizedBox(height: AppSpace.sm),
            MiniMap(
              latitude: recipient.latitude,
              longitude: recipient.longitude,
              height: 180,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              '${recipient.latitude.toStringAsFixed(6)}, '
              '${recipient.longitude.toStringAsFixed(6)}',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    icon: Icons.call_outlined,
                    label: 'Panggil',
                    onPressed: hasPhone ? () => _call(recipient) : null,
                    kind: _ActionKind.filled,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _ActionButton(
                    icon: Icons.directions_outlined,
                    label: 'Arah',
                    onPressed: () => _directions(recipient),
                    kind: _ActionKind.tonal,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _ActionButton(
                    icon: Icons.copy_outlined,
                    label: 'Salin',
                    onPressed:
                        hasAddress ? () => _copyAddress(recipient) : null,
                    kind: _ActionKind.outlined,
                  ),
                ),
              ],
            ),
            if (canEdit) ...[
              const SizedBox(height: AppSpace.lg),
              _AidAction(recipient: recipient),
            ],
            const SizedBox(height: AppSpace.lg),
            OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(
                context,
                AppRoutes.edit,
                arguments: recipient,
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Ubah'),
            ),
            if (canEdit) ...[
              const SizedBox(height: AppSpace.xl),
              _AidHistory(recipient: recipient),
            ],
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

/// Butang "Rekod bantuan" atau label "Sudah terima dalam <aktiviti>".
class _AidAction extends ConsumerWidget {
  const _AidAction({required this.recipient});
  final Recipient recipient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currentActivityProvider);
    final history = ref.watch(aidHistoryProvider(recipient.id));

    final activity = current.valueOrNull;
    if (current.isLoading || history.isLoading) {
      return const Center(
          child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (activity == null) {
      return const AppCard(
        child: Row(children: [
          Icon(Icons.info_outline),
          SizedBox(width: AppSpace.md),
          Expanded(
              child: Text(
                  'Tiada aktiviti semasa. Minta admin menetapkannya sebelum merekod bantuan.')),
        ]),
      );
    }
    final received =
        history.valueOrNull?.any((r) => r.activityId == activity.id) ?? false;
    if (received) {
      return AppCard(
        child: ReceivedTag(label: 'Sudah terima dalam ${activity.name}'),
      );
    }
    return FilledButton.icon(
      onPressed: () => Navigator.pushNamed(
        context,
        AppRoutes.aid,
        arguments: AidFormArgs(recipient),
      ),
      icon: const Icon(Icons.volunteer_activism_outlined),
      label: Text('Rekod bantuan (${activity.name})',
          maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _AidHistory extends ConsumerWidget {
  const _AidHistory({required this.recipient});
  final Recipient recipient;

  Future<void> _delete(BuildContext context, WidgetRef ref, AidRecord r,
      String activityName) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded,
            color: Theme.of(ctx).colorScheme.error),
        title: const Text('Padam rekod bantuan?'),
        content: Text(
            'Rekod bantuan dalam "$activityName" akan dipadam. Tindakan ini tidak boleh dibatalkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Padam'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final done =
        await ref.read(aidActionControllerProvider.notifier).delete(r.id);
    if (!context.mounted) return;
    if (done) {
      AppSnack.success(context, 'Rekod bantuan dipadam');
    } else {
      AppSnack.error(
          context, friendlyError(ref.read(aidActionControllerProvider).error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(aidHistoryProvider(recipient.id));
    final activities = ref.watch(activityListProvider).valueOrNull ?? const [];
    String nameOf(String id) {
      for (final a in activities) {
        if (a.id == id) return a.name;
      }
      return 'Aktiviti';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(title: 'Sejarah sumbangan', icon: Icons.history),
        const SizedBox(height: AppSpace.sm),
        history.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppCard(
            child: Row(children: [
              const Expanded(
                  child: Text('Sejarah sumbangan tidak dapat dimuatkan.')),
              TextButton(
                onPressed: () =>
                    ref.invalidate(aidHistoryProvider(recipient.id)),
                child: const Text('Cuba lagi'),
              ),
            ]),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const AppCard(
                  child: Text('Belum ada rekod bantuan untuk penerima ini.'));
            }
            return Column(
              children: [
                for (final r in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: AppCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(nameOf(r.activityId),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: AppSpace.xs),
                                Text(
                                  [
                                    formatDateBm(r.givenAt),
                                    if (r.aidType != null)
                                      kAidTypes[r.aidType] ?? r.aidType!,
                                    if (r.amountRm != null)
                                      'RM ${r.amountRm!.toStringAsFixed(2)}',
                                  ].join(' · '),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant),
                                ),
                                if (r.packages.isNotEmpty) ...[
                                  const SizedBox(height: AppSpace.xs),
                                  for (final p in r.packages)
                                    Text(p.describe(),
                                        style: theme.textTheme.bodySmall),
                                ],
                                if (r.tags.isNotEmpty) ...[
                                  const SizedBox(height: AppSpace.xs),
                                  Wrap(
                                    spacing: AppSpace.xs,
                                    runSpacing: AppSpace.xs,
                                    children: [
                                      for (final t in r.tags)
                                        Chip(
                                          label: Text(kAidTags[t] ?? t),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                    ],
                                  ),
                                ],
                                if (r.householdSize != null ||
                                    r.monthlyIncomeRm != null ||
                                    r.housing != null) ...[
                                  const SizedBox(height: AppSpace.xs),
                                  Text(
                                    [
                                      if (r.householdSize != null)
                                        '${r.householdSize} orang isi rumah',
                                      if (r.monthlyIncomeRm != null)
                                        'Pendapatan RM ${r.monthlyIncomeRm!.toStringAsFixed(0)}',
                                      if (r.housing != null)
                                        kHousingTypes[r.housing] ?? r.housing!,
                                    ].join(' · '),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                                if ((r.notes ?? '').trim().isNotEmpty) ...[
                                  const SizedBox(height: AppSpace.sm),
                                  Text(r.notes!.trim(),
                                      style: theme.textTheme.bodyMedium),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ubah rekod bantuan',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              AppRoutes.aid,
                              arguments: AidFormArgs(recipient, record: r),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Padam rekod bantuan',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _delete(context, ref, r, nameOf(r.activityId)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
