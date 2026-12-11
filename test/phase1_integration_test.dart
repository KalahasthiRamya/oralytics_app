import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oralytics_app/providers/health_provider.dart';
import 'package:oralytics_app/providers/theme_provider.dart';
import 'package:oralytics_app/providers/user_provider.dart';
import 'package:oralytics_app/screens/ai_analysis_screen.dart';
import 'package:oralytics_app/screens/assessment_screen.dart';
import 'package:oralytics_app/screens/community_stories_screen.dart';
import 'package:oralytics_app/screens/edit_profile_screen.dart';
import 'package:oralytics_app/screens/email_verification_screen.dart';
import 'package:oralytics_app/screens/forgot_password_screen.dart';
import 'package:oralytics_app/screens/home_screen.dart';
import 'package:oralytics_app/screens/login_screen.dart';
import 'package:oralytics_app/screens/main_navigation.dart';
import 'package:oralytics_app/screens/notifications_screen.dart';
import 'package:oralytics_app/screens/privacy_settings_screen.dart';
import 'package:oralytics_app/screens/profile_screen.dart';
import 'package:oralytics_app/screens/recovery_center_screen.dart';
import 'package:oralytics_app/screens/signup_screen.dart';
import 'package:oralytics_app/services/api_service.dart';
import 'package:oralytics_app/services/firebase_service.dart';
import 'package:oralytics_app/theme/app_theme.dart';
import 'package:oralytics_app/widgets/country_phone_input.dart';
import 'package:oralytics_app/widgets/interactive_tooth_map.dart';

class _MockClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request req) handler;
  _MockClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = http.Request(request.method, request.url)..headers.addAll(request.headers);
    if (request is http.Request) {
      req.bodyBytes = request.bodyBytes;
    }
    final res = await handler(req);
    return http.StreamedResponse(Stream.value(utf8.encode(res.body)), res.statusCode, headers: res.headers);
  }
}

void main() {
  group('Phase 1 Integration & Isolation Tests', () {
    tearDown(() {
      ApiService.debugCandidateBaseUrlsOverride = null;
      ApiService.debugHttpClientOverride = null;
      ApiService.debugRequestTimeoutOverride = null;
      FirebaseService.debugSignUpOverride = null;
      FirebaseService.debugSignInOverride = null;
      FirebaseService.debugSendEmailVerificationOverride = null;
      FirebaseService.debugReloadAndVerifyOverride = null;
      FirebaseService.debugSendPasswordResetOverride = null;
      FirebaseService.debugChangePasswordOverride = null;
      FirebaseService.debugSignOutOverride = null;
      FirebaseService.debugGetIdTokenOverride = null;
      EditProfileScreen.debugIsWebOverride = null;
      AiAnalysisScreen.debugIsWebOverride = null;
    });

    test('HealthProvider isolates cached habit data by user ID and resets on logout', () async {
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_A',
        HealthProvider.storageKeyHealthMetric('user_A', 'todayCigarettes'): 5,
        HealthProvider.storageKeyHealthMetric('user_A', 'oralHealthScore'): 62,
        HealthProvider.storageKeyHealthMetric('user_B', 'todayCigarettes'): 1,
        HealthProvider.storageKeyHealthMetric('user_B', 'oralHealthScore'): 91,
      });

      final prefs = await SharedPreferences.getInstance();
      final health = HealthProvider(prefs, syncOnStart: false);

      expect(health.todayCigarettes, 5);
      expect(health.oralHealthScore, 62);

      // Logout clears in-memory state cleanly
      health.updateSessionUser(newUserId: null);
      expect(health.todayCigarettes, 0);
      expect(health.oralHealthScore, 78);

      // Switching to User B loads User B's scoped data, never User A's
      health.updateSessionUser(newUserId: 'user_B');
      expect(health.todayCigarettes, 1);
      expect(health.oralHealthScore, 91);
    });

    test('ApiService automatically refreshes expired access token on HTTP 401 and retries', () async {
      SharedPreferences.setMockInitialValues({
        'access_token': 'expired_access_token',
        'refresh_token': 'valid_refresh_token',
      });

      int profileAttempts = 0;
      int refreshCalls = 0;

      ApiService.debugCandidateBaseUrlsOverride = ['http://mock.oralytics.local/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshCalls++;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'token': 'fresh_access_token',
                'refreshToken': 'rotated_refresh_token',
              }
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/user/profile')) {
          profileAttempts++;
          if (req.headers['Authorization'] == 'Bearer expired_access_token') {
            return http.Response(jsonEncode({'success': false, 'message': 'Expired'}), 401);
          }
          if (req.headers['Authorization'] == 'Bearer fresh_access_token') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'name': 'Refreshed User'}}),
              200,
            );
          }
        }
        return http.Response('{}', 404);
      });

      final res = await ApiService.getProfile();
      final prefs = await SharedPreferences.getInstance();

      expect(refreshCalls, 1);
      expect(profileAttempts, 2);
      expect(res['success'], isTrue);
      expect(res['data']['name'], 'Refreshed User');
      expect(prefs.getString('access_token'), 'fresh_access_token');
      expect(prefs.getString('refresh_token'), 'rotated_refresh_token');
    });

    testWidgets('HomeScreen and InteractiveToothMap render on mobile viewport without overflow and expose Community Stories & Oral Cancer Self-Check', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'mobile_user_1',
        'user_name': 'Mobile Tester',
        'access_token': 'jwt_abc',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: HomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(InteractiveToothMap), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Oral Cancer Self-Check'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Oral Cancer Self-Check'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Community Stories'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Community Stories'), findsOneWidget);
    });

    testWidgets('RecoveryCenterScreen Alcohol tab uses real alcoholFreeDays instead of hardcoded 7 Days', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'rec_user_1',
        HealthProvider.storageKeyHealthMetric('rec_user_1', 'alcoholFreeDays'): 19,
        HealthProvider.storageKeyHealthMetric('rec_user_1', 'smokeFreeDays'): 4,
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const RecoveryCenterScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alcohol'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Community Stories'), 300, scrollable: find.byType(Scrollable).last);
      expect(find.text('Community Stories'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('19 Days'), 300, scrollable: find.byType(Scrollable).last);
      expect(find.text('19 Days'), findsOneWidget);
      expect(find.text('7 Days'), findsNothing);
    });

    test('Strict API mode uses only configured URL and omits local/private fallbacks', () {
      const stagingUrl = 'https://oralytics-backend-staging.onrender.com/api';

      final strictMobile = ApiService.resolveCandidateBaseUrls(
        configuredApiUrl: stagingUrl,
        strictApiUrl: true,
        isWeb: false,
      );
      expect(strictMobile, [stagingUrl]);

      final strictWeb = ApiService.resolveCandidateBaseUrls(
        configuredApiUrl: '  $stagingUrl  ',
        strictApiUrl: true,
        isWeb: true,
        webBaseUri: Uri.parse('https://web.oralytics.test'),
      );
      expect(strictWeb, [stagingUrl]);

      final strictMissing = ApiService.resolveCandidateBaseUrls(
        configuredApiUrl: '',
        strictApiUrl: true,
        isWeb: false,
      );
      expect(strictMissing, isEmpty);
    });

    test('Normal API mode retains local/emulator/LAN fallback endpoints', () {
      final defaultNormal = ApiService.resolveCandidateBaseUrls(
        configuredApiUrl: '',
        strictApiUrl: false,
        isWeb: false,
      );
      expect(defaultNormal.length, 7);
      expect(defaultNormal, containsAllInOrder([
        'http://127.0.0.1:3000/api',
        'http://localhost:3000/api',
        'http://10.0.2.2:3000/api',
      ]));

      const customUrl = 'https://custom.oralytics.test/api';
      final withCustom = ApiService.resolveCandidateBaseUrls(
        configuredApiUrl: customUrl,
        strictApiUrl: false,
        isWeb: false,
      );
      expect(withCustom.first, customUrl);
      expect(withCustom.length, 8);
      expect(withCustom.contains('http://10.0.2.2:3000/api'), isTrue);
    });

    test('API timeout defaults to 4s, respects positive overrides, and applies to strict requests', () async {
      expect(ApiService.requestTimeout, const Duration(seconds: 4));
      expect(ApiService.resolveRequestTimeout(60), const Duration(seconds: 60));
      expect(ApiService.resolveRequestTimeout(0), const Duration(seconds: 4));
      expect(ApiService.resolveRequestTimeout(-5), const Duration(seconds: 4));

      SharedPreferences.setMockInitialValues({});
      final requestedUrls = <String>[];
      ApiService.debugCandidateBaseUrlsOverride = ['https://strict-only.oralytics.test/api'];
      ApiService.debugRequestTimeoutOverride = const Duration(milliseconds: 50);
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        requestedUrls.add(req.url.toString());
        await Future.delayed(const Duration(milliseconds: 200));
        return http.Response('{"success": true}', 200);
      });

      final loginRes = await ApiService.login('mock_firebase_id_token_timeout');
      expect(loginRes['success'], isFalse);
      expect(loginRes['statusCode'], 503);
      expect(requestedUrls, ['https://strict-only.oralytics.test/api/auth/login']);
    });

    testWidgets('CommunityStoriesScreen applies candidateBaseUrls and configurable timeout consistently', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final requestedUrls = <String>[];

      ApiService.debugCandidateBaseUrlsOverride = ['https://strict-stories.oralytics.test/api'];
      ApiService.debugRequestTimeoutOverride = const Duration(milliseconds: 50);

      final mockClient = _MockClient((req) async {
        requestedUrls.add(req.url.toString());
        return Completer<http.Response>().future;
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
          ],
          child: MaterialApp(
            home: CommunityStoriesScreen(
              prefs: prefs,
              httpClient: mockClient,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      expect(requestedUrls, ['https://strict-stories.oralytics.test/api/community/stories']);
    });

    test('CountryPhoneInput normalizes and validates E.164 phone numbers cleanly', () {
      // 1. Indian number with +91 selected
      const inLocal = '9876543210';
      expect(
        CountryPhoneInput.normalizeToE164(inLocal, dialCode: '+91'),
        '+919876543210',
      );
      expect(CountryPhoneInput.isValidE164('+919876543210'), isTrue);
      expect(CountryPhoneInput.validatePhoneNumber(inLocal, dialCode: '+91'), isNull);

      // 2. Another selected country code (+44, +1, +971)
      expect(
        CountryPhoneInput.normalizeToE164('7911123456', dialCode: '+44'),
        '+447911123456',
      );
      expect(
        CountryPhoneInput.validatePhoneNumber('7911123456', dialCode: '+44'),
        isNull,
      );
      expect(
        CountryPhoneInput.normalizeToE164('4155550199', dialCode: '+1'),
        '+14155550199',
      );
      expect(
        CountryPhoneInput.validatePhoneNumber('501234567', dialCode: '+971'),
        isNull,
      );

      // 3. Already-prefixed international number
      expect(
        CountryPhoneInput.normalizeToE164('+919876543210', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('+447911123456', dialCode: '+91'),
        '+447911123456',
      );
      expect(CountryPhoneInput.isValidE164('+447911123456'), isTrue);

      // 4. Leading zeroes stripped appropriately
      expect(
        CountryPhoneInput.normalizeToE164('09876543210', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('009876543210', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('07911 123456', dialCode: '+44'),
        '+447911123456',
      );
      expect(
        CountryPhoneInput.normalizeToE164('+91 09876543210', dialCode: '+91'),
        '+919876543210',
      );

      // 5. Spaces, hyphens, and parentheses stripped cleanly
      expect(
        CountryPhoneInput.normalizeToE164(' 98765 - 43210 ', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('(415) 555-0199', dialCode: '+1'),
        '+14155550199',
      );
      expect(
        CountryPhoneInput.normalizeToE164('(+91) 98765-43210', dialCode: '+91'),
        '+919876543210',
      );

      // 6. Invalid and incomplete numbers rejected
      expect(CountryPhoneInput.validatePhoneNumber('', dialCode: '+91'), isNotNull);
      expect(CountryPhoneInput.validatePhoneNumber('12345', dialCode: '+91'), isNotNull);
      expect(CountryPhoneInput.validatePhoneNumber('987654321', dialCode: '+91'), isNotNull);
      expect(CountryPhoneInput.validatePhoneNumber('98765432101', dialCode: '+91'), isNotNull);
      expect(CountryPhoneInput.validatePhoneNumber('98765abc10', dialCode: '+91'), isNotNull);
      expect(CountryPhoneInput.validatePhoneNumber('+1 123', dialCode: '+1'), isNotNull);
      expect(CountryPhoneInput.validatePhoneNumber('000000', dialCode: '+91'), isNotNull);

      // 7. Duplicate country codes prevented while preserving valid local numbers starting with 91
      expect(
        CountryPhoneInput.normalizeToE164('+91 9876543210', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('+91+919876543210', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('919876543210', dialCode: '+91'),
        '+919876543210',
      );
      expect(
        CountryPhoneInput.normalizeToE164('14155550199', dialCode: '+1'),
        '+14155550199',
      );
      // 10-digit local Indian mobile starting with 91 must still receive +91
      expect(
        CountryPhoneInput.normalizeToE164('9100012345', dialCode: '+91'),
        '+919100012345',
      );
    });

    testWidgets('LoginScreen authenticates via Firebase Email/Password, sends ID token (never password), persists session, and handles Firebase errors', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      Map<String, dynamic>? capturedBody;
      bool simulateWrongPassword = true;

      FirebaseService.debugSignInOverride = ({required email, required password}) async {
        if (simulateWrongPassword) {
          return {
            'success': false,
            'code': 'invalid-credential',
            'message': FirebaseService.mapAuthErrorMessage('invalid-credential'),
          };
        }
        return {
          'success': true,
          'uid': 'fb_uid_login_1',
          'email': email,
          'emailVerified': true,
          'idToken': 'fb_id_token_login_1',
        };
      };

      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          capturedBody = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'token': 'email_jwt_access',
                'refreshToken': 'email_jwt_refresh',
                'user': {
                  'id': 'mongo_email_user_1',
                  'firebaseUid': 'fb_uid_login_1',
                  'name': 'QA Email User',
                  'email': 'qa.email@oralytics.test',
                },
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Phone, OTP, Google, Microsoft, and Apple controls must not exist
      expect(find.text('Phone / OTP'), findsNothing);
      expect(find.text('Send 6-Digit SMS Code'), findsNothing);
      expect(find.text('Google'), findsNothing);
      expect(find.text('Microsoft'), findsNothing);
      expect(find.text('Apple'), findsNothing);

      // Invalid email is rejected by form validation without calling Firebase or backend
      await tester.enterText(find.byType(TextFormField).first, '+919876543210');
      await tester.enterText(find.byType(TextFormField).last, 'Secret123!');
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(find.text('Enter a valid registered email address'), findsOneWidget);
      expect(capturedBody, isNull);

      // Firebase invalid credential stops before calling backend and displays friendly error
      await tester.enterText(find.byType(TextFormField).first, '  QA.Email@Oralytics.Test ');
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(capturedBody, isNull);
      expect(find.textContaining('Incorrect email address or password'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);

      // Valid Firebase login sends only idToken to /auth/login, persists session, and navigates to MainNavigation
      simulateWrongPassword = false;
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(capturedBody, isNotNull);
      expect(capturedBody!['idToken'], 'fb_id_token_login_1');
      expect(capturedBody!.containsKey('password'), isFalse);
      expect(prefs.getString('access_token'), 'email_jwt_access');
      expect(prefs.getString('refresh_token'), 'email_jwt_refresh');
      expect(prefs.getBool('isLoggedIn'), isTrue);
      expect(find.byType(MainNavigation), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('SignupScreen sends verification email, blocks unverified access until verified, refreshes token, and proceeds', (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      Map<String, dynamic>? capturedSignupBody;
      bool emailNowVerified = false;

      FirebaseService.debugSignUpOverride = ({required email, required password}) async {
        return {
          'success': true,
          'uid': 'fb_uid_signup_1',
          'email': email,
          'emailVerified': false,
          'verificationEmailSent': true,
        };
      };

      FirebaseService.debugReloadAndVerifyOverride = () async {
        if (!emailNowVerified) {
          return {
            'success': false,
            'emailVerified': false,
            'code': 'email-not-verified',
            'message': FirebaseService.mapAuthErrorMessage('email-not-verified'),
          };
        }
        return {
          'success': true,
          'emailVerified': true,
          'uid': 'fb_uid_signup_1',
          'email': 'new.patient@oralytics.test',
          'idToken': 'fb_refreshed_verified_signup_token',
        };
      };

      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        if (req.url.path.endsWith('/auth/signup')) {
          capturedSignupBody = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'token': 'signup_jwt_access',
                'refreshToken': 'signup_jwt_refresh',
                'user': {
                  'id': 'mongo_signup_user_1',
                  'firebaseUid': 'fb_uid_signup_1',
                  'name': 'New Firebase Patient',
                  'email': 'new.patient@oralytics.test',
                  'isEmailVerified': true,
                },
              },
            }),
            201,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(
            home: SignupScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'New Firebase Patient');
      await tester.enterText(fields.at(1), 'new.patient@oralytics.test');
      await tester.enterText(fields.at(2), '9876543210');
      await tester.enterText(fields.at(4), 'StrongPass123!');
      await tester.enterText(fields.at(5), 'StrongPass123!');

      final createBtn = find.widgetWithText(ElevatedButton, 'Next: Health Assessment');
      await tester.ensureVisible(createBtn);
      await tester.tap(createBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Before email verification: MUST NOT call backend or grant protected access
      expect(capturedSignupBody, isNull);
      expect(prefs.getString('access_token'), isNull);
      expect(prefs.getBool('isLoggedIn'), isNot(true));
      expect(find.byType(EmailVerificationScreen), findsOneWidget);
      expect(find.text('Email Verification Required'), findsOneWidget);

      // Tapping continue while still unverified keeps user blocked on EmailVerificationScreen
      await tester.tap(find.text('I\'ve Verified — Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(capturedSignupBody, isNull);
      expect(find.byType(EmailVerificationScreen), findsOneWidget);
      expect(find.textContaining('Email verification required'), findsWidgets);

      // After verifying in Firebase inbox, refreshed token completes signup cleanly
      emailNowVerified = true;
      await tester.tap(find.text('I\'ve Verified — Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(capturedSignupBody, isNotNull);
      expect(capturedSignupBody!['idToken'], 'fb_refreshed_verified_signup_token');
      expect(capturedSignupBody!['name'], 'New Firebase Patient');
      expect(capturedSignupBody!.containsKey('password'), isFalse);
      expect(capturedSignupBody!.containsKey('confirmPassword'), isFalse);
      expect(prefs.getString('access_token'), 'signup_jwt_access');
      expect(prefs.getBool('isLoggedIn'), isTrue);
      expect(find.byType(AssessmentScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('LoginScreen blocks unverified Firebase account, routes to EmailVerificationScreen, and refreshes token after verification', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      Map<String, dynamic>? capturedLoginBody;
      bool emailNowVerified = false;

      FirebaseService.debugSignInOverride = ({required email, required password}) async {
        return {
          'success': true,
          'uid': 'fb_unverified_login_uid',
          'email': email,
          'emailVerified': false,
        };
      };

      FirebaseService.debugReloadAndVerifyOverride = () async {
        if (!emailNowVerified) {
          return {
            'success': false,
            'emailVerified': false,
            'code': 'email-not-verified',
            'message': FirebaseService.mapAuthErrorMessage('email-not-verified'),
          };
        }
        return {
          'success': true,
          'emailVerified': true,
          'uid': 'fb_unverified_login_uid',
          'email': 'verify.login@oralytics.test',
          'idToken': 'fb_refreshed_verified_login_token',
        };
      };

      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          capturedLoginBody = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'token': 'verified_login_jwt',
                'refreshToken': 'verified_login_refresh',
                'user': {
                  'id': 'mongo_verified_login_user',
                  'firebaseUid': 'fb_unverified_login_uid',
                  'name': 'Verified User',
                  'email': 'verify.login@oralytics.test',
                  'isEmailVerified': true,
                },
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(find.byType(TextFormField).first, 'verify.login@oralytics.test');
      await tester.enterText(find.byType(TextFormField).last, 'Secret123!');
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(capturedLoginBody, isNull);
      expect(prefs.getString('access_token'), isNull);
      expect(find.byType(EmailVerificationScreen), findsOneWidget);

      emailNowVerified = true;
      await tester.tap(find.text('I\'ve Verified — Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(capturedLoginBody, isNotNull);
      expect(capturedLoginBody!['idToken'], 'fb_refreshed_verified_login_token');
      expect(prefs.getString('access_token'), 'verified_login_jwt');
      expect(prefs.getBool('isLoggedIn'), isTrue);
      expect(find.byType(MainNavigation), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ForgotPasswordScreen uses Firebase sendPasswordResetEmail only, handles errors, and shows Back to Sign In', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      int backendCalls = 0;
      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        backendCalls++;
        return http.Response('{}', 200);
      });

      bool simulateRateLimitError = true;
      String? resetEmailCalledWith;
      FirebaseService.debugSendPasswordResetOverride = (email) async {
        resetEmailCalledWith = email;
        if (simulateRateLimitError) {
          return {
            'success': false,
            'code': 'too-many-requests',
            'message': FirebaseService.mapAuthErrorMessage('too-many-requests'),
          };
        }
        return {
          'success': true,
          'message':
              'If an account exists for that email address, Firebase has sent a password reset link. Please check your inbox and spam folder.',
        };
      };

      await tester.pumpWidget(const MaterialApp(home: ForgotPasswordScreen()));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'reset.user@oralytics.test');
      await tester.tap(find.text('Send Reset Link'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Error must NOT display success state and must NOT call legacy backend
      expect(backendCalls, 0);
      expect(resetEmailCalledWith, 'reset.user@oralytics.test');
      expect(find.text('Reset Link Sent!'), findsNothing);
      expect(find.textContaining('Too many attempts'), findsWidgets);

      // Success triggers Reset Link Sent! and generic confirmation without calling backend
      simulateRateLimitError = false;
      await tester.tap(find.text('Send Reset Link'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(backendCalls, 0);
      expect(find.text('Reset Link Sent!'), findsOneWidget);
      expect(find.text('Back to Sign In'), findsOneWidget);
      expect(
        find.textContaining('If an account exists for that email address, Firebase has sent a password reset link'),
        findsWidgets,
      );

      await tester.pumpWidget(const SizedBox());
    });

    test('UserProvider logout signs out of Firebase and clears persisted session tokens cleanly', () async {
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'access_token': 'jwt_access_1',
        'refresh_token': 'jwt_refresh_1',
        'user_uid': 'mongo_uid_1',
      });
      bool firebaseSignOutCalled = false;
      FirebaseService.debugSignOutOverride = () async {
        firebaseSignOutCalled = true;
      };
      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final prefs = await SharedPreferences.getInstance();
      final userProvider = UserProvider(prefs);
      expect(userProvider.isLoggedIn, isTrue);

      await userProvider.logout();

      expect(firebaseSignOutCalled, isTrue);
      expect(userProvider.isLoggedIn, isFalse);
      expect(prefs.getBool('isLoggedIn'), isFalse);
      expect(prefs.getString('access_token'), isNull);
      expect(prefs.getString('refresh_token'), isNull);
    });

    testWidgets('EditProfileScreen locks email as read-only and UserProvider surfaces backend rejection without corrupting email', (tester) async {
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'access_token': 'valid_access_token',
        'user_uid': 'user_edit_1',
        'user_name': 'Verified User',
        'user_email': 'verified.user@oralytics.test',
        'user_phone': '+919876543210',
        'user_age': '29',
        'user_gender': 'Female',
      });

      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        if (req.url.path.endsWith('/user/profile') && req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'user_edit_1',
                'name': 'Verified User',
                'email': 'verified.user@oralytics.test',
                'phone': '+919876543210',
                'age': '29',
                'gender': 'Female',
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/user/profile') && req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'Email address cannot be modified directly. Email changes must be completed through verified Firebase Authentication.',
            }),
            400,
          );
        }
        return http.Response('{}', 404);
      });

      final prefs = await SharedPreferences.getInstance();
      final userProvider = UserProvider(prefs);

      // Direct provider check: attempting to change email fails and keeps stored email intact
      final rejectedDirect = await userProvider.updateProfile(
        'Attempt Name',
        'spoofed@oralytics.test',
      );
      expect(rejectedDirect, isFalse);
      expect(userProvider.email, 'verified.user@oralytics.test');
      expect(userProvider.name, 'Verified User');
      expect(prefs.getString('user_email'), 'verified.user@oralytics.test');
      expect(userProvider.lastProfileUpdateError, contains('Firebase Authentication'));

      // Direct provider check: backend HTTP 400 error surfaces actual message without overwriting prefs
      final rejectedServer = await userProvider.updateProfile(
        'Server Reject Name',
        'verified.user@oralytics.test',
      );
      expect(rejectedServer, isFalse);
      expect(userProvider.name, 'Verified User');
      expect(userProvider.lastProfileUpdateError, contains('Email address cannot be modified directly'));

      // Widget check: EditProfileScreen email TextField is read-only with verification helper text
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<UserProvider>.value(value: userProvider),
            ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Managed through verified Firebase Authentication and cannot be changed here.'),
        findsOneWidget,
      );
      final emailField = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Email Address'),
          matching: find.byType(TextField),
        ),
      );
      expect(emailField.readOnly, isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    test('EditProfileScreen.resolveInitialAvatarFile skips File checks on Web and empty paths', () {
      expect(
        EditProfileScreen.resolveInitialAvatarFile('blob:http://localhost/avatar', isWeb: true),
        isNull,
      );
      expect(
        EditProfileScreen.resolveInitialAvatarFile(null, isWeb: false),
        isNull,
      );
      expect(
        EditProfileScreen.resolveInitialAvatarFile('', isWeb: false),
        isNull,
      );
      expect(
        EditProfileScreen.resolveInitialAvatarFile('/nonexistent/oralytics/avatar.png', isWeb: false),
        isNull,
      );
    });

    testWidgets('EditProfileScreen initializes safely on Web with avatarPath and renders NetworkImage', (tester) async {
      EditProfileScreen.debugIsWebOverride = true;
      addTearDown(() => EditProfileScreen.debugIsWebOverride = null);

      SharedPreferences.setMockInitialValues({
        'isLoggedIn': false,
        'user_uid': 'web_avatar_user',
        'user_name': 'Web User',
        'user_email': 'web@oralytics.test',
        'user_avatar_path': 'blob:http://localhost/web-avatar-1',
      });

      final prefs = await SharedPreferences.getInstance();
      final userProvider = UserProvider(prefs);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<UserProvider>.value(value: userProvider),
            ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isA<NetworkImage>());
      expect((avatar.backgroundImage as NetworkImage).url, 'blob:http://localhost/web-avatar-1');
      expect(find.byIcon(Icons.person), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('AiAnalysisScreen renders NetworkImage fallback on Web and preserves Image.file on non-Web', (tester) async {
      // Web path: must render Image.network and handle broken image gracefully via errorBuilder
      AiAnalysisScreen.debugIsWebOverride = true;
      addTearDown(() => AiAnalysisScreen.debugIsWebOverride = null);

      await tester.pumpWidget(
        MaterialApp(
          home: AiAnalysisScreen(
            imagePickerOverride: (_) async => XFile('blob:http://localhost/scan-preview-1'),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Gallery'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final webImage = tester.widget<Image>(find.byType(Image));
      expect(webImage.image, isA<NetworkImage>());
      expect((webImage.image as NetworkImage).url, 'blob:http://localhost/scan-preview-1');
      expect(find.text('Image preview unavailable'), findsOneWidget);

      // Non-Web path: must preserve Image.file rendering
      AiAnalysisScreen.debugIsWebOverride = false;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: AiAnalysisScreen(
            imagePickerOverride: (_) async => XFile('/tmp/local_oral_scan.jpg'),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Gallery'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final nativeImage = tester.widget<Image>(find.byType(Image));
      expect(nativeImage.image, isA<FileImage>());

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('CommunityStoriesScreen loads remote API list, deduplicates synced stories, and syncs create/like with offline fallback', (tester) async {
      // Seed cache with one already-synced server story and one unsynced local note
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': false,
        'access_token': 'community_test_jwt',
        'user_name': 'Community Tester',
        CommunityStoriesScreen.storageKey: jsonEncode([
          {
            'id': '6758b52c9e1234567890aaaa',
            'name': 'Old Cached Name',
            'milestone': '30 Days',
            'story': 'Cached synced story',
            'likes': 1,
            'isLiked': false,
            'isUserCreated': true,
            'isEducationalSample': false,
          },
          {
            'id': 'local_9999',
            'name': 'Offline Note',
            'milestone': '7 Days',
            'story': 'Unsynced offline reflection',
            'likes': 0,
            'isLiked': false,
            'isUserCreated': true,
            'isEducationalSample': false,
          },
        ]),
      });

      final prefs = await SharedPreferences.getInstance();
      final calledEndpoints = <String>[];

      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        calledEndpoints.add('${req.method} ${req.url.path}');
        if (req.method == 'GET' && req.url.path.endsWith('/community/stories')) {
          return http.Response(
            jsonEncode([
              {
                'id': '6758b52c9e1234567890aaaa',
                'name': 'Synced Author',
                'milestone': '45 Days',
                'story': 'Updated server story',
                'likes': 4,
                'isLiked': false,
                'isUserCreated': true,
                'isEducationalSample': false,
              },
            ]),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path.endsWith('/community/stories')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': '6758b52c9e1234567890bbbb',
              'name': body['name'],
              'milestone': body['milestone'],
              'story': body['story'],
              'likes': 0,
              'isLiked': false,
              'isUserCreated': true,
              'isEducationalSample': false,
            }),
            201,
          );
        }
        if (req.method == 'POST' && req.url.path.endsWith('/community/stories/6758b52c9e1234567890bbbb/like')) {
          return http.Response(
            jsonEncode({'id': '6758b52c9e1234567890bbbb', 'likes': 1, 'isLiked': true}),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
          ],
          child: MaterialApp(home: CommunityStoriesScreen(prefs: prefs)),
        ),
      );
      await tester.pumpAndSettle();

      // Remote list loaded, synced story deduplicated, unsynced local_ note preserved
      expect(calledEndpoints, contains('GET /api/community/stories'));
      expect(find.text('Updated server story'), findsOneWidget);
      expect(find.text('Cached synced story'), findsNothing);
      expect(find.text('Unsynced offline reflection'), findsOneWidget);

      // Share story online via POST /api/community/stories
      await tester.tap(find.text('Share My Story'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Shared from Flutter integration test');
      await tester.tap(find.text('Save Note Locally'));
      await tester.pumpAndSettle();

      expect(calledEndpoints, contains('POST /api/community/stories'));
      expect(find.text('Shared from Flutter integration test'), findsOneWidget);

      // Like the newly created server story -> calls POST /like
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await tester.pumpAndSettle();
      expect(calledEndpoints, contains('POST /api/community/stories/6758b52c9e1234567890bbbb/like'));
      expect(find.text('1 Likes'), findsOneWidget);

      // Offline fallback: when POST returns 503, still saves a local_ note gracefully
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        return http.Response(jsonEncode({'success': false}), 503);
      });
      await tester.tap(find.text('Share My Story'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Offline fallback note');
      await tester.tap(find.text('Save Note Locally'));
      await tester.pumpAndSettle();

      expect(find.text('Offline fallback note'), findsOneWidget);
      final cached = CommunityStoriesScreen.loadCachedStories(prefs);
      expect(cached.any((s) => s['story'] == 'Offline fallback note' && (s['id'] as String).startsWith('local_')), isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    test('HealthProvider.markNotificationAsRead syncs backend_1 with ids payload while local notif_1 stays local-only', () async {
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'access_token': 'notif_sync_jwt',
        'user_uid': 'notif_sync_user',
      });

      final markReadPayloads = <Map<String, dynamic>>[];
      ApiService.debugCandidateBaseUrlsOverride = ['https://mock.oralytics.test/api'];
      ApiService.debugHttpClientOverride = _MockClient((req) async {
        if (req.url.path.endsWith('/notifications') && req.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {'id': 1, 'title': 'Brushing Reminder', 'body': 'Brush tonight', 'read': false},
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/notifications/mark-read') && req.method == 'POST') {
          markReadPayloads.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final prefs = await SharedPreferences.getInstance();
      final health = HealthProvider(prefs);
      await health.fetchNotifications();
      await Future.delayed(const Duration(milliseconds: 20));
      markReadPayloads.clear();

      // Local-only demonstration notification must not trigger a backend request
      health.markNotificationAsRead('notif_1');
      await Future.delayed(const Duration(milliseconds: 20));
      expect(markReadPayloads, isEmpty);
      expect(
        prefs.getStringList(HealthProvider.storageKeyReadNotificationIds('notif_sync_user')),
        contains('notif_1'),
      );

      // Server-backed notification must post {'ids': ['1']}
      health.markNotificationAsRead('backend_1');
      await Future.delayed(const Duration(milliseconds: 30));
      expect(markReadPayloads, [
        {'ids': ['1']},
      ]);

      // Toggling from read -> unread does not call mark-read; toggling back to read syncs {'ids': ['1']}
      health.toggleNotificationReadStatus('backend_1');
      await Future.delayed(const Duration(milliseconds: 20));
      expect(markReadPayloads.length, 1);

      health.toggleNotificationReadStatus('backend_1');
      await Future.delayed(const Duration(milliseconds: 30));
      expect(markReadPayloads.length, 2);
      expect(markReadPayloads.last, {'ids': ['1']});
    });

    testWidgets('EditProfileScreen email lock visual clarity, NotificationsScreen wellness notice, and ProfileScreen Delete Account navigation', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({
        'isLoggedIn': false,
        'user_uid': 'ui_polish_user',
        'user_name': 'UI Polish User',
        'user_email': 'polish@oralytics.test',
      });
      final prefs = await SharedPreferences.getInstance();
      final userProvider = UserProvider(prefs);

      // 1. EditProfileScreen email field is readOnly with forbidden cursor and lock icon
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<UserProvider>.value(value: userProvider),
            ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final emailTextField = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Email Address'),
          matching: find.byType(TextField),
        ),
      );
      expect(emailTextField.readOnly, isTrue);
      expect(emailTextField.mouseCursor, SystemMouseCursors.forbidden);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      // 2. NotificationsScreen shows WELLNESS REMINDERS banner
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
          ],
          child: const MaterialApp(home: NotificationsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('WELLNESS REMINDERS'), findsOneWidget);
      expect(
        find.text('Activity reminders and habit milestones sync with your account and are informational only—not verified clinical appointments or medical diagnoses.'),
        findsOneWidget,
      );

      // 3. ProfileScreen surfaces Delete Account button routing to PrivacySettingsScreen
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<UserProvider>.value(value: userProvider),
            ChangeNotifierProvider(create: (_) => HealthProvider(prefs, syncOnStart: false)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1800));
      await tester.pumpAndSettle();

      final deleteBtn = find.text('Delete Account');
      await tester.scrollUntilVisible(
        deleteBtn,
        300.0,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      expect(deleteBtn, findsOneWidget);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.byType(PrivacySettingsScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
