import 'package:flutter/material.dart';

import '../core/app_spacing.dart';
import '../core/relative_time.dart';
import '../models/infaq.dart';
import 'section_widgets.dart';

class InfaqCard extends StatelessWidget {
  const InfaqCard({super.key, required this.infaq, required this.onTap});
  final Infaq infaq;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final name = infaq.name.trim();
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final addr = infaq.address.trim();

    return Semantics(
      button: true,
      label: 'Buka butiran ${infaq.name}',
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
                      const SizedBox(width: AppSpace.sm),
                      Text(relativeTimeBm(infaq.createdAt),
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
                          infaq.phoneNumber.isEmpty ? '-' : infaq.phoneNumber,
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
