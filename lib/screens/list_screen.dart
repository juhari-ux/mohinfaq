import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../core/app_spacing.dart';
import '../models/recipient.dart';
import '../providers/aid_providers.dart';
import '../providers/aid_status_providers.dart';
import '../providers/auth_providers.dart';
import '../providers/recipient_providers.dart';
import '../widgets/account_menu.dart';
import '../widgets/empty_state.dart';
import '../widgets/recipient_card.dart';
import '../widgets/section_widgets.dart';
import '../widgets/skeleton.dart';

class ListScreen extends ConsumerStatefulWidget {
  const ListScreen({super.key});

  @override
  ConsumerState<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends ConsumerState<ListScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(recipientListProvider);
    try {
      await ref.read(recipientListProvider.future);
    } catch (_) {
      // Ralat dipaparkan oleh keadaan error provider.
    }
  }

  List<Recipient> _filter(List<Recipient> items, String query) {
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
    final infaqAsync = ref.watch(recipientListProvider);
    final canEdit = ref.watch(canEditProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penerima'),
        actions: const [AccountMenu()],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.recipientNew),
              tooltip: 'Tambah penerima',
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          // Pengawal skrol utama disediakan oleh MainShell (ketik tab aktif
          // untuk skrol ke atas).
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.sm, AppSpace.lg, 96),
          children: [
            if (!canEdit) const _RoleBanner(),
            infaqAsync.when(
              loading: () => const _SkeletonColumn(),
              error: (e, _) => EmptyState(
                title: 'Gagal dimuatkan',
                subtitle: 'Sila semak sambungan internet dan cuba lagi.',
                onRetry: () => ref.invalidate(recipientListProvider),
              ),
              data: (items) => _buildData(context, items),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildData(BuildContext context, List<Recipient> items) {
    final theme = Theme.of(context);
    final canEdit = ref.watch(canEditProvider);
    final query = _searchCtrl.text;
    final filtered = _filter(items, query);
    final searching = query.trim().isNotEmpty;
    final counts = ref.watch(aidCountsProvider).valueOrNull ?? const {};
    final received =
        ref.watch(currentAidRecipientIdsProvider).valueOrNull ?? const {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchCtrl,
          // Teks BM: jangan biar autocorrect iOS/Android menukar perkataan.
          autocorrect: false,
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
          _MessageBlock(
            icon: Icons.inbox_outlined,
            title: 'Belum ada penerima',
            message: canEdit
                ? 'Tekan butang Tambah untuk menyimpan penerima pertama anda.'
                : 'Belum ada penerima dalam senarai.',
          )
        else if (filtered.isEmpty)
          _MessageBlock(
            icon: Icons.search_off_outlined,
            title: 'Tiada padanan',
            message: 'Tiada penerima sepadan dengan "${query.trim()}".',
            actionLabel: 'Kosongkan carian',
            onAction: _clearSearch,
          )
        else ...[
          Text(
            searching
                ? '${filtered.length} hasil ditemui'
                : '${filtered.length} penerima',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpace.sm),
          for (final recipient in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: RecipientCard(
                recipient: recipient,
                aidCount: counts[recipient.id] ?? 0,
                receivedCurrent: received.contains(recipient.id),
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.detail,
                  arguments: recipient,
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

/// Banner untuk anon dan pending (tiada butang tulis).
class _RoleBanner extends ConsumerWidget {
  const _RoleBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggedIn = ref.watch(isLoggedInProvider);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: AppCard(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg, vertical: AppSpace.md),
        child: Row(
          children: [
            Icon(loggedIn ? Icons.hourglass_top : Icons.lock_outline,
                color: theme.colorScheme.primary),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(
                loggedIn
                    ? 'Akaun menunggu kelulusan admin'
                    : 'Log masuk untuk merekod',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: loggedIn
                  ? () => ref.invalidate(userProfileProvider)
                  : () => Navigator.of(context, rootNavigator: true)
                      .pushNamed(AppRoutes.login),
              child: Text(loggedIn ? 'Semak semula' : 'Log masuk'),
            ),
          ],
        ),
      ),
    );
  }
}
