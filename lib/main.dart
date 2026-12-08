import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_constants.dart';
import 'core/app_router.dart';
import 'core/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Poppins disertakan dalam assets/fonts/, jadi tiada muat turun semasa app dibuka.
  GoogleFonts.config.allowRuntimeFetching = false;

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
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      initialRoute: AppRoutes.list,
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
