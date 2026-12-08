import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_router.dart';
import '../providers/auth_providers.dart';

String roleLabelBm(String role) {
  switch (role) {
    case 'admin':
      return 'Pentadbir';
    case 'editor':
      return 'Penyunting';
    default:
      return 'Menunggu kelulusan';
  }
}

/// Butang Log masuk bila belum login; menu akaun bila sudah login.
class AccountMenu extends ConsumerWidget {
  const AccountMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggedIn = ref.watch(isLoggedInProvider);
    if (!loggedIn) {
      return IconButton(
        tooltip: 'Log masuk',
        onPressed: () => Navigator.pushNamed(context, AppRoutes.login),
        icon: const Icon(Icons.login),
      );
    }

    final profile = ref.watch(userProfileProvider).valueOrNull;
    final email = ref.watch(authSessionProvider).valueOrNull?.user.email ?? '';
    final name = (profile?.fullName?.trim().isNotEmpty ?? false)
        ? profile!.fullName!.trim()
        : email;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return PopupMenuButton<String>(
      tooltip: 'Akaun',
      icon: CircleAvatar(
        radius: 16,
        backgroundColor: Theme.of(context).colorScheme.secondary,
        foregroundColor: Theme.of(context).colorScheme.onSecondary,
        child: Text(initial, style: const TextStyle(fontSize: 14)),
      ),
      onSelected: (v) {
        if (v == 'logout') ref.read(authServiceProvider).signOut();
        if (v == 'activities') {
          Navigator.pushNamed(context, AppRoutes.activities);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(roleLabelBm(profile?.role ?? 'pending')),
            ],
          ),
        ),
        const PopupMenuDivider(),
        if (profile?.isAdmin ?? false)
          const PopupMenuItem<String>(
            value: 'activities',
            child: Row(children: [
              Icon(Icons.event_outlined, size: 20),
              SizedBox(width: 12),
              Text('Aktiviti'),
            ]),
          ),
        const PopupMenuItem<String>(
          value: 'logout',
          child: Row(children: [
            Icon(Icons.logout, size: 20),
            SizedBox(width: 12),
            Text('Log keluar'),
          ]),
        ),
      ],
    );
  }
}
