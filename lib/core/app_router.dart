import 'package:flutter/material.dart';
import '../models/infaq.dart';
import '../screens/add_infaq_screen.dart';
import '../screens/edit_screen.dart';
import '../screens/list_screen.dart';
import '../screens/map_screen.dart';

class AppRoutes {
  static const list = '/';
  static const add = '/add';
  static const map = '/map';
  static const edit = '/edit';
}

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.list:
        return MaterialPageRoute(builder: (_) => const ListScreen());
      case AppRoutes.add:
        return MaterialPageRoute(builder: (_) => const AddInfaqScreen());
      case AppRoutes.map:
        return MaterialPageRoute(builder: (_) => const MapScreen());
      case AppRoutes.edit:
        final infaq = settings.arguments as Infaq;
        return MaterialPageRoute(builder: (_) => EditScreen(infaq: infaq));
      default:
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Route not found')),
          ),
        );
    }
  }
}
