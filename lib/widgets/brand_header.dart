import 'package:flutter/material.dart';

import '../core/app_spacing.dart';
import '../core/app_theme.dart';

/// Kepala jenama biru dengan teks putih untuk skrin login dan daftar.
class BrandHeader extends StatelessWidget {
  const BrandHeader(
      {super.key, this.tagline = 'Rekod penerima dan bantuan infaq'});
  final String tagline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg, vertical: AppSpace.xl),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, AppColors.navyVariant],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .12),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            child: const Icon(Icons.volunteer_activism,
                size: 32, color: Colors.white),
          ),
          const SizedBox(height: AppSpace.md),
          Text('MohInfaq',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: AppSpace.xs),
          Text(tagline,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: Colors.white.withValues(alpha: .85))),
        ],
      ),
    );
  }
}
