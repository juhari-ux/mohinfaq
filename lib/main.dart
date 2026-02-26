import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_constants.dart';
import 'core/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );

  runApp(const ProviderScope(child: MohInfaqApp()));
}

class MohInfaqApp extends StatelessWidget {
  const MohInfaqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MohInfaq',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
      ),
      initialRoute: AppRoutes.list,
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
