import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'onboarding_screen.dart';
import 'login_screen.dart';
import 'main_navigation.dart';
import '../providers/user_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _logoController;
  late Animation<double> _logoScale;
  
  late AnimationController _textController;
  late Animation<Offset> _textSlide;
  late Animation<double> _textFade;

  @override
  void initState() {
    super.initState();
    
    // Logo Animation: Explosive Elastic Out
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _logoScale = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(
      parent: _logoController,
      curve: Curves.elasticOut,
    ));

    // Text Animation: Staggered Slide Up & Fade
    _textController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(CurvedAnimation(
      parent: _textController,
      curve: Curves.easeOutCubic,
    ));
    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(
      parent: _textController,
      curve: Curves.easeOutCubic,
    ));

    _startSequence();
  }

  void _startSequence() async {
    // 1. Fire Logo
    _logoController.forward();
    
    // 2. Wait for logo to hit peak
    await Future.delayed(const Duration(milliseconds: 500));
    
    // 3. Fire Text if still mounted
    if (mounted) {
      _textController.forward();
    }
    
    // 4. Hold for reading
    await Future.delayed(const Duration(milliseconds: 2500));
    
    // 5. Navigate away
    if (mounted) {
      final user = Provider.of<UserProvider>(context, listen: false);
      final hasCompletedOnboarding = user.prefs.getBool('has_completed_onboarding') ?? false;

      final Widget nextScreen;
      if (user.isLoggedIn) {
        nextScreen = const MainNavigation();
      } else if (hasCompletedOnboarding) {
        nextScreen = const LoginScreen();
      } else {
        nextScreen = const OnboardingScreen();
      }
      
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 800),
          pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.colorScheme.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Explosive Hero Logo
            ScaleTransition(
              scale: _logoScale,
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.onPrimary.withOpacity(0.15),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 30,
                      spreadRadius: 5,
                      offset: const Offset(0, 10),
                    )
                  ],
                ),
                child: Icon(Icons.health_and_safety, size: 100, color: theme.colorScheme.onPrimary),
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Staggered Title
            SlideTransition(
              position: _textSlide,
              child: FadeTransition(
                opacity: _textFade,
                child: Text(
                  'Oralytics',
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: theme.colorScheme.onPrimary,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            // Staggered Subtitle
            SlideTransition(
              position: _textSlide,
              child: FadeTransition(
                opacity: _textFade,
                child: Text(
                  'Track habits. Protect your smile.',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.onPrimary.withOpacity(0.9),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
