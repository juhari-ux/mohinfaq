import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_providers.dart';
import '../screens/login_screen.dart';
import '../models/infaq.dart';
import '../screens/add_infaq_screen.dart';
import '../widgets/auth_guard.dart';
import '../screens/detail_screen.dart';
import '../screens/edit_screen.dart';
import '../screens/list_screen.dart';
import '../screens/map_screen.dart';

class AppRoutes {
  static const list = '/';
  static const add = '/add';
  static const map = '/map';
  static const edit = '/edit';
  static const login = '/login';
  static const detail = '/detail';
}

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.list:
        return MaterialPageRoute(builder: (_) => const ListScreen());
      case AppRoutes.add:
        return MaterialPageRoute(
            builder: (_) => const AuthGuard(child: AddInfaqScreen()));
      case AppRoutes.map:
        return MaterialPageRoute(builder: (_) => const MapScreen());
      case AppRoutes.detail:
        final d = settings.arguments;
        if (d is! Infaq) return _notFound();
        return MaterialPageRoute(builder: (_) => DetailScreen(infaq: d));
      case AppRoutes.login:
        return MaterialPageRoute(builder: (_) => const _LoginRoute());
      case AppRoutes.edit:
        final args = settings.arguments;
        if (args is! Infaq) return _notFound();
        final infaq = args;
        return MaterialPageRoute(
            builder: (_) => AuthGuard(child: EditScreen(infaq: infaq)));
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
