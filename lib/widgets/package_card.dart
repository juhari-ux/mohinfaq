import 'package:flutter/material.dart';

import '../core/app_spacing.dart';
import '../models/aid_package.dart';
import 'section_widgets.dart';

class PackageCard extends StatelessWidget {
  const PackageCard({
    super.key,
    required this.pkg,
    required this.onEdit,
    required this.onDelete,
    required this.onAddItem,
    required this.onEditItem,
    required this.onDeleteItem,
  });
  final AidPackage pkg;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddItem;
  final void Function(AidPackageItem) onEditItem;
  final void Function(AidPackageItem) onDeleteItem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(pkg.name,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              IconButton(
                tooltip: 'Ubah pakej',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Padam pakej',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              ),
            ],
          ),
          if ((pkg.notes ?? '').trim().isNotEmpty)
            Text(pkg.notes!.trim(), style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpace.xs),
          if (pkg.items.isEmpty)
            Text('Belum ada item.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          for (final i in pkg.items)
            Row(
              children: [
                Expanded(child: Text(i.label)),
                IconButton(
                  tooltip: 'Ubah item',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => onEditItem(i),
                ),
                IconButton(
                  tooltip: 'Padam item',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => onDeleteItem(i),
                ),
              ],
            ),
          const SizedBox(height: AppSpace.xs),
          TextButton.icon(
            onPressed: onAddItem,
            icon: const Icon(Icons.add),
            label: const Text('Tambah item'),
          ),
        ],
      ),
    );
  }
}
