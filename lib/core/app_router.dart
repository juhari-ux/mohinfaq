import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../screens/login_screen.dart';
import '../models/recipient.dart';
import '../models/aid_record.dart';
import '../screens/activities_screen.dart';
import '../screens/aid_form_screen.dart';
import '../screens/recipient_form_screen.dart';
import '../screens/recipient_search_screen.dart';
import '../widgets/auth_guard.dart';
import '../screens/detail_screen.dart';
import '../screens/list_screen.dart';
import '../screens/map_screen.dart';

class AppRoutes {
  static const list = '/';
  static const add = '/add'; // Cari penerima
  static const map = '/map';
  static const edit = '/edit'; // Ubah penerima
  static const recipientNew = '/recipient/new';
  static const aid = '/aid'; // Borang bantuan
  static const activities = '/activities';
  static const login = '/login';
  static const detail = '/detail';
}

/// Argumen untuk borang bantuan: [record] null = rekod baharu.
class AidFormArgs {
  const AidFormArgs(this.recipient, {this.record});
  final Recipient recipient;
  final AidRecord? record;
}

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.list:
        return MaterialPageRoute(builder: (_) => const ListScreen());
      case AppRoutes.add:
        return MaterialPageRoute(
            builder: (_) => const AuthGuard(child: RecipientSearchScreen()));
      case AppRoutes.recipientNew:
        return MaterialPageRoute(
            builder: (_) => const AuthGuard(child: RecipientFormScreen()));
      case AppRoutes.map:
        return MaterialPageRoute(builder: (_) => const MapScreen());
      case AppRoutes.detail:
        final d = settings.arguments;
        if (d is! Recipient) return _notFound();
        return MaterialPageRoute(builder: (_) => DetailScreen(recipient: d));
      case AppRoutes.login:
        return MaterialPageRoute(builder: (_) => const _LoginRoute());
      case AppRoutes.edit:
        final r = settings.arguments;
        if (r is! Recipient) return _notFound();
        return MaterialPageRoute(
            builder: (_) => AuthGuard(child: RecipientFormScreen(initial: r)));
      case AppRoutes.aid:
        final a = settings.arguments;
        if (a is! AidFormArgs) return _notFound();
        return MaterialPageRoute(
            builder: (_) => AuthGuard(
                child:
                    AidFormScreen(recipient: a.recipient, record: a.record)));
      case AppRoutes.activities:
        return MaterialPageRoute(
            builder: (_) =>
                const AuthGuard(adminOnly: true, child: ActivitiesScreen()));
      default:
        return _notFound();
    }
  }

  static Route<dynamic> _notFound() {
    return MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Halaman tidak dijumpai')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Halaman yang dicari tidak wujud.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).canPop()
                      ? Navigator.of(context).pop()
                      : Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.list),
                  child: const Text('Kembali'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Laluan login dari butang AppBar: tutup sendiri selepas berjaya login.
class _LoginRoute extends ConsumerWidget {
  const _LoginRoute();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<bool>(isLoggedInProvider, (prev, next) {
      if (next && Navigator.of(context).canPop()) Navigator.of(context).pop();
    });
    return const LoginScreen();
  }
}
