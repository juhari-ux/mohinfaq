import 'package:flutter/material.dart';

import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../core/relative_time.dart';
import '../models/recipient.dart';
import 'section_widgets.dart';

class RecipientCard extends StatelessWidget {
  const RecipientCard({
    super.key,
    required this.recipient,
    required this.onTap,
    this.aidCount = 0,
    this.receivedCurrent = false,
    this.editHint = false,
  });
  final Recipient recipient;
  final VoidCallback onTap;

  /// Jumlah rekod bantuan (lencana "2x" bila lebih daripada 1).
  final int aidCount;

  /// Sudah menerima bantuan dalam aktiviti semasa.
  final bool receivedCurrent;

  /// Baris kedua "Ketik untuk ubah" di bawah lencana (aliran beri sumbangan).
  final bool editHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final name = recipient.name.trim();
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final addr = recipient.address.trim();

    return Semantics(
      button: true,
      label: 'Buka butiran ${recipient.name}',
      child: AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: theme.colorScheme.onPrimary,
              child: Text(initial,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name.isEmpty ? '-' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (aidCount > 1) ...[
                        const SizedBox(width: AppSpace.sm),
                        _CountBadge(count: aidCount),
                      ],
                      const SizedBox(width: AppSpace.sm),
                      Text(relativeTimeBm(recipient.createdAt),
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: muted)),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Row(
                    children: [
                      Icon(Icons.phone_outlined, size: 16, color: muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          recipient.phoneNumber.isEmpty
                              ? '-'
                              : recipient.phoneNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: muted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.home_outlined, size: 16, color: muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          addr.isEmpty ? '-' : addr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ),
                    ],
                  ),
                  if (receivedCurrent) ...[
                    const SizedBox(height: AppSpace.sm),
                    const ReceivedTag(),
                    if (editHint)
                      Text('Ketik untuk ubah',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Menerima bantuan $count kali',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Text(
          '${count}x',
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Tanda "Sudah terima" bagi aktiviti semasa.
class ReceivedTag extends StatelessWidget {
  const ReceivedTag({super.key, this.label = 'Sudah terima'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle, size: 16, color: scheme.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}
