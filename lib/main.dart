import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'providers/user_provider.dart';
import 'providers/health_provider.dart';
import 'providers/theme_provider.dart';
import 'services/firebase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Initialize Firebase (with safe fallback for pending credentials)
  await FirebaseService.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
        ChangeNotifierProxyProvider<UserProvider, HealthProvider>(
          create: (_) => HealthProvider(prefs),
          update: (_, user, health) {
            final targetUid = user.isLoggedIn && user.uid.trim().isNotEmpty ? user.uid.trim() : null;
            health!.updateSessionUser(newUserId: targetUid);
            return health;
          },
        ),
        ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
      ],
      child: const OralyticsApp(),
    ),
  );
}

class OralyticsApp extends StatelessWidget {
  const OralyticsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    
    return MaterialApp(
      title: 'Oralytics',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeProvider.themeMode,
      home: const SplashScreen(),
    );
  }
}
