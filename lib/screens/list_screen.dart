import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../core/app_theme.dart';
import '../models/infaq.dart';
import '../providers/auth_providers.dart';
import '../providers/infaq_providers.dart';
import '../widgets/account_menu.dart';
import '../widgets/empty_state.dart';
import '../widgets/infaq_card.dart';
import '../widgets/section_widgets.dart';
import '../widgets/skeleton.dart';

class ListScreen extends ConsumerStatefulWidget {
  const ListScreen({super.key});

  @override
  ConsumerState<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends ConsumerState<ListScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _fabExtended = true;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    final extended = _scrollCtrl.offset < 24;
    if (extended != _fabExtended) setState(() => _fabExtended = extended);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(infaqListProvider);
    try {
      await ref.read(infaqListProvider.future);
    } catch (_) {
      // Ralat dipaparkan oleh keadaan error provider.
    }
  }

  List<Infaq> _filter(List<Infaq> items, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((x) {
      return x.name.toLowerCase().contains(q) ||
          x.phoneNumber.toLowerCase().contains(q) ||
          x.address.toLowerCase().contains(q);
    }).toList();
  }

  void _clearSearch() {
    _searchCtrl.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final infaqAsync = ref.watch(infaqListProvider);
    final items = infaqAsync.valueOrNull;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, AppRoutes.add),
        tooltip: 'Tambah rekod',
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
        isExtended: _fabExtended,
      ),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        // Ikon status bar putih di atas kepala biru.
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: RefreshIndicator(
          onRefresh: _refresh,
          edgeOffset: MediaQuery.paddingOf(context).top + 80,
          child: ListView(
            controller: _scrollCtrl,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _HomeHeader(
                count: items?.length,
                stats: items == null ? null : _stats(items),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: infaqAsync.when(
                  loading: () => const _SkeletonColumn(),
                  error: (e, _) => EmptyState(
                    title: 'Gagal dimuatkan',
                    subtitle: 'Sila semak sambungan internet dan cuba lagi.',
                    onRetry: () => ref.invalidate(infaqListProvider),
                  ),
                  data: (items) => _buildData(context, items),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ({int total, int today, int week}) _stats(List<Infaq> items) {
    final now = DateTime.now();
    final today = items.where((e) {
      final dt = e.createdAt?.toLocal();
      return dt != null &&
          dt.year == now.year &&
          dt.month == now.month &&
          dt.day == now.day;
    }).length;
    final weekAgo = now.subtract(const Duration(days: 7));
    final week =
        items.where((e) => e.createdAt?.isAfter(weekAgo) ?? false).length;
    return (total: items.length, today: today, week: week);
  }

  Widget _buildData(BuildContext context, List<Infaq> items) {
    final theme = Theme.of(context);
    final query = _searchCtrl.text;
    final filtered = _filter(items, query);
    final searching = query.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ruang untuk kad statistik yang bertindih separuh pada kepala.
        const SizedBox(height: AppSpace.lg),
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari nama, telefon, alamat...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: searching
                ? IconButton(
                    tooltip: 'Kosongkan carian',
                    icon: const Icon(Icons.close),
                    onPressed: _clearSearch,
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        if (items.isEmpty)
          const _MessageBlock(
            icon: Icons.inbox_outlined,
            title: 'Belum ada rekod',
            message:
                'Tekan butang Tambah untuk menyimpan lokasi infaq pertama anda.',
          )
        else if (filtered.isEmpty)
          _MessageBlock(
            icon: Icons.search_off_outlined,
            title: 'Tiada padanan',
            message: 'Tiada rekod sepadan dengan "${query.trim()}".',
            actionLabel: 'Kosongkan carian',
            onAction: _clearSearch,
          )
        else ...[
          Text(
            searching
                ? '${filtered.length} hasil ditemui'
                : 'Semua Rekod (${filtered.length})',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpace.sm),
          for (final infaq in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: InfaqCard(
                infaq: infaq,
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.detail,
                  arguments: infaq,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _SkeletonColumn extends StatelessWidget {
  const _SkeletonColumn();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: AppSpace.xl * 2),
      child: Column(
        children: [
          SkeletonBox(height: 84, radius: AppRadius.lg),
          SizedBox(height: AppSpace.md),
          SkeletonBox(height: 84, radius: AppRadius.lg),
          SizedBox(height: AppSpace.md),
          SkeletonBox(height: 84, radius: AppRadius.lg),
        ],
      ),
    );
  }
}

/// Kepala biru melengkung dengan ucapan, bilangan rekod dan kad statistik
/// yang bertindih separuh di bawahnya.
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.count, required this.stats});
  final int? count;
  final ({int total, int today, int week})? stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final loggedIn = ref.watch(isLoggedInProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final email = ref.watch(authSessionProvider).valueOrNull?.user.email ?? '';

    String greeting = 'Selamat datang';
    if (loggedIn) {
      final full = profile?.fullName?.trim() ?? '';
      final name = full.isNotEmpty ? full : email.split('@').first;
      if (name.isNotEmpty) greeting = 'Assalamualaikum, $name';
    }

    final top = MediaQuery.paddingOf(context).top;
    final whiteIcons = Theme(
      data: theme.copyWith(
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: Colors.white),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Paparan Peta',
            onPressed: () => Navigator.pushNamed(context, AppRoutes.map),
            icon: const Icon(Icons.map_outlined),
          ),
          const AccountMenu(),
        ],
      ),
    );

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
              AppSpace.lg, top + AppSpace.sm, AppSpace.sm, AppSpace.xl),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy, AppColors.navyVariant],
            ),
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.xl + AppSpace.xs),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.volunteer_activism,
                      color: AppColors.gold, size: 22),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text('MohInfaq',
                        style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                  whiteIcons,
                ],
              ),
              const SizedBox(height: AppSpace.md),
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.md),
                child: Text(
                  greeting,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Flexible(
                    child: Text(
                      count == null
                          ? 'Memuatkan rekod...'
                          : '$count rekod disimpan',
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: .85)),
                    ),
                  ),
                ],
              ),
              // Ruang bawah supaya separuh kad statistik masuk dalam biru.
              const SizedBox(height: AppSpace.xl + AppSpace.md),
            ],
          ),
        ),
        if (stats != null)
          Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 0.5,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Row(
                children: [
                  Expanded(
                      child:
                          _StatTile(label: 'Jumlah', value: '${stats!.total}')),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                      child: _StatTile(
                          label: 'Hari ini', value: '${stats!.today}')),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                      child:
                          _StatTile(label: '7 hari', value: '${stats!.week}')),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md, vertical: AppSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _MessageBlock extends StatelessWidget {
  const _MessageBlock({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        children: [
          Icon(icon, size: 44, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpace.sm),
          Text(title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.xs),
          Text(message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpace.md),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.close),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
