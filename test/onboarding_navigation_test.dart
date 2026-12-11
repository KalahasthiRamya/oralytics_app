import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oralytics_app/screens/onboarding_screen.dart';
import 'package:oralytics_app/screens/login_screen.dart';
import 'package:oralytics_app/screens/splash_screen.dart';
import 'package:oralytics_app/screens/main_navigation.dart';
import 'package:oralytics_app/providers/user_provider.dart';
import 'package:oralytics_app/providers/health_provider.dart';
import 'package:oralytics_app/providers/theme_provider.dart';
import 'package:oralytics_app/theme/app_theme.dart';

Widget createTestApp({
  required SharedPreferences prefs,
  Widget? home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
      ChangeNotifierProvider(create: (_) => HealthProvider(prefs)),
      ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: home ?? const SplashScreen(),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('First launch: SplashScreen routes to OnboardingScreen when not logged in and no prior completion', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(createTestApp(prefs: prefs, home: const SplashScreen()));

    // Run splash timer (500ms + 2500ms) + 800ms transition
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pump(const Duration(milliseconds: 900));

    // Verify OnboardingScreen is active
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Track Your Habits'), findsOneWidget);
  });

  testWidgets('Onboarding advances with Next, saves completion, and opens LoginScreen on Get Started', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(createTestApp(prefs: prefs, home: const OnboardingScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Page 0 verification
    expect(find.text('Track Your Habits'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    // Tap Next -> Advance to Page 1
    final nextBtn = find.widgetWithText(ElevatedButton, 'Next');
    await tester.tap(nextBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    // Page 1 verification
    expect(find.text('AI-Powered Insights'), findsOneWidget);

    // Tap Next -> Advance to Page 2 (Final page)
    await tester.tap(nextBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    // Page 2 verification
    expect(find.text('Recovery Support'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Before tapping Get Started, flag should not be true
    expect(prefs.getBool('has_completed_onboarding'), isNot(true));

    // Tap Get Started -> Saves flag and navigates to LoginScreen
    final getStartedBtn = find.widgetWithText(ElevatedButton, 'Get Started');
    await tester.tap(getStartedBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    // Verify persistence and destination
    expect(prefs.getBool('has_completed_onboarding'), true);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('Skip button saves completion and navigates directly to LoginScreen from page 0', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(createTestApp(prefs: prefs, home: const OnboardingScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Before tapping Skip, flag should not be true
    expect(prefs.getBool('has_completed_onboarding'), isNot(true));

    // Tap Skip -> Saves flag and navigates to LoginScreen
    final skipBtn = find.widgetWithText(TextButton, 'Skip');
    await tester.tap(skipBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    // Verify persistence and destination
    expect(prefs.getBool('has_completed_onboarding'), true);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('Restarting app after onboarding opens LoginScreen instead of OnboardingScreen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    SharedPreferences.setMockInitialValues({
      'isLoggedIn': false,
      'has_completed_onboarding': true,
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(createTestApp(prefs: prefs, home: const SplashScreen()));

    // Run splash sequence
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pump(const Duration(milliseconds: 900));

    // Verify LoginScreen is opened directly, bypassing OnboardingScreen
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('Logged-in users still reach MainNavigation directly from SplashScreen', (tester) async {
    tester.view.physicalSize = const Size(1440, 2560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    SharedPreferences.setMockInitialValues({
      'isLoggedIn': true,
      'has_completed_onboarding': true,
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(createTestApp(prefs: prefs, home: const SplashScreen()));

    // Run splash sequence
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pump(const Duration(milliseconds: 900));

    // Clear layout overflow notification from pre-existing HomeScreen tooth map
    tester.takeException();

    // Verify MainNavigation is opened directly
    expect(find.byType(MainNavigation), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(OnboardingScreen), findsNothing);
  });
}
