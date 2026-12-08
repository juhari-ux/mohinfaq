import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../screens/login_screen.dart';
import 'app_loading.dart';
import 'empty_state.dart';

/// Belum login: skrin login. Login tapi role pending atau profil tiada:
/// skrin menunggu kelulusan. Editor atau admin: kandungan asal.
class AuthGuard extends ConsumerWidget {
  const AuthGuard({super.key, required this.child, this.adminOnly = false});
  final Widget child;

  /// Hanya admin boleh membuka kandungan (cth. skrin Aktiviti).
  final bool adminOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggedIn = ref.watch(isLoggedInProvider);
    if (!loggedIn) return const LoginScreen();

    final profile = ref.watch(userProfileProvider);
    return profile.when(
      loading: () =>
          const Scaffold(body: AppLoading(label: 'Menyemak akaun...')),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          title: 'Gagal menyemak akaun',
          subtitle: 'Sila semak sambungan internet dan cuba lagi.',
          onRetry: () => ref.invalidate(userProfileProvider),
        ),
      ),
      data: (p) {
        if (p == null || !p.canEdit) return const _PendingApproval();
        if (adminOnly && !p.isAdmin) return const _AdminOnly();
        return child;
      },
    );
  }
}

class _PendingApproval extends ConsumerWidget {
  const _PendingApproval();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menunggu Kelulusan')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.hourglass_top, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Akaun anda menunggu kelulusan admin',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Anda masih boleh melihat senarai dan peta. Menambah, mengubah dan memadam rekod hanya selepas akaun diluluskan.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(userProfileProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Semak semula'),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () => ref.read(authServiceProvider).signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log Keluar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminOnly extends StatelessWidget {
  const _AdminOnly();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Akses Terhad')),
      body: const EmptyState(
        title: 'Hanya admin',
        subtitle: 'Skrin ini hanya boleh dibuka oleh admin.',
      ),
    );
  }
}
