import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'utils/app_theme.dart';
import 'screens/brand_landing_screen.dart';
import 'screens/gemma_setup_screen.dart';
import 'screens/profiles_home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    try {
      await FlutterGemma.initialize();
    } catch (e) {
      debugPrint('FlutterGemma initialization skipped: $e');
    }
  } else {
    debugPrint('Skipping FlutterGemma initialization on web.');
  }
  runApp(const SLDApp());
}

class SLDApp extends StatelessWidget {
  const SLDApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SLD Assessment Tool',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const BrandLandingScreen(),
      routes: {
        '/gemma-setup': (context) => const GemmaSetupScreen(),
        '/profiles': (context) => const ProfilesHomeScreen(),
      },
    );
  }
}
