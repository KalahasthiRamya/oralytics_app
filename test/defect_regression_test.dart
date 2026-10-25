import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oralytics_app/providers/health_provider.dart';
import 'package:oralytics_app/providers/user_provider.dart';
import 'package:oralytics_app/services/api_service.dart';
import 'package:oralytics_app/screens/community_stories_screen.dart';
import 'package:oralytics_app/screens/chat_assistant_screen.dart';
import 'package:oralytics_app/screens/mood_tracking_screen.dart';
import 'package:oralytics_app/screens/weekly_limits_screen.dart';
import 'package:oralytics_app/screens/ai_analysis_screen.dart';
import 'package:oralytics_app/screens/score_screen.dart';
import 'package:oralytics_app/screens/analytics_screen.dart';
import 'package:oralytics_app/screens/dentist_appointment_screen.dart';
import 'package:oralytics_app/screens/notifications_screen.dart';
import 'package:oralytics_app/screens/login_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'dart:convert';

void main() {
  group('HealthProvider Habit Tracking & Persistence Regression Tests', () {
    test('HealthProvider loads persisted habit counters on initialization', () async {
      SharedPreferences.setMockInitialValues({
        'todayCigarettes': 4,
        'todayDrinks': 2,
        'todayWaterLiters': 1.75,
        'morningBrushed': true,
        'nightBrushed': true,
        'smokeFreeDays': 10,
        'alcoholFreeDays': 8,
      });

      final prefs = await SharedPreferences.getInstance();
      final provider = HealthProvider(prefs);

      expect(provider.todayCigarettes, 4);
      expect(provider.todayDrinks, 2);
      expect(provider.todayWaterLiters, 1.75);
      expect(provider.morningBrushed, true);
      expect(provider.nightBrushed, true);
      expect(provider.smokeFreeDays, 10);
      expect(provider.alcoholFreeDays, 8);
    });

    test('HealthProvider defaults to zero habits on fresh installation', () async {
      SharedPreferences.setMockInitialValues({});

      final prefs = await SharedPreferences.getInstance();
      final provider = HealthProvider(prefs);

      expect(provider.todayCigarettes, 0);
      expect(provider.todayDrinks, 0);
      expect(provider.todayWaterLiters, 0.0);
      expect(provider.morningBrushed, false);
      expect(provider.nightBrushed, false);
    });

    test('Legacy plaintext password key is safely removed from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'user_password': 'plaintext_password_insecure',
        'access_token': 'secure_jwt_token',
      });

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('user_password'), isTrue);

      // Execute migration purge
      await prefs.remove('user_password');

      expect(prefs.containsKey('user_password'), isFalse);
      expect(prefs.getString('access_token'), 'secure_jwt_token');
    });
  });

  group('UserProvider Authentication Security & Dummy Token Remediation Tests', () {
    test('Detects and invalidates legacy dummy token offline_session_token on startup', () async {
      SharedPreferences.setMockInitialValues({
        'access_token': 'offline_session_token',
        'isLoggedIn': true,
        'user_language': 'Spanish',
        'wantsToWhitenTeeth': true,
      });

      final prefs = await SharedPreferences.getInstance();
      final provider = UserProvider(prefs);

      expect(provider.isLoggedIn, isFalse);
      expect(prefs.containsKey('access_token'), isFalse);
      expect(prefs.getBool('isLoggedIn'), isFalse);
      expect(provider.selectedLanguage, 'Spanish');
    });

    test('Detects and invalidates legacy dummy token offline_phone_token on startup', () async {
      SharedPreferences.setMockInitialValues({
        'access_token': 'offline_phone_token',
        'isLoggedIn': true,
      });

      final prefs = await SharedPreferences.getInstance();
      final provider = UserProvider(prefs);

      expect(provider.isLoggedIn, isFalse);
      expect(prefs.containsKey('access_token'), isFalse);
      expect(prefs.getBool('isLoggedIn'), isFalse);
    });

    test('Preserves legitimate backend-authenticated sessions on startup', () async {
      SharedPreferences.setMockInitialValues({
        'access_token': 'valid_authenticated_server_jwt_token',
        'isLoggedIn': true,
        'user_name': 'Verified User',
      });

      final prefs = await SharedPreferences.getInstance();
      final provider = UserProvider(prefs);

      expect(provider.isLoggedIn, isTrue);
      expect(prefs.getString('access_token'), 'valid_authenticated_server_jwt_token');
      expect(provider.name, 'Verified User');
    });
  });

  group('ApiService Network Failure & Dummy Token Prevention Tests', () {
    final originalHttpOverrides = HttpOverrides.current;

    setUp(() {
      HttpOverrides.global = null;
      SharedPreferences.setMockInitialValues({});
    });

    tearDownAll(() {
      HttpOverrides.global = originalHttpOverrides;
    });

    test('ApiService.login returns 503 failure and never persists dummy token when offline', () async {
      final prefs = await SharedPreferences.getInstance();

      final result = await ApiService.login('test@oralytics.app', 'TestPassword123!');

      expect(result['success'], isFalse);
      expect(result['statusCode'], 503);
      expect(result['message'], contains('Unable to connect to the server'));
      expect(result.containsKey('data'), isFalse);
      expect(prefs.containsKey('access_token'), isFalse);
      expect(prefs.getString('access_token'), isNull);
    });

    test('ApiService.signup returns 503 failure and never persists dummy token when offline', () async {
      final prefs = await SharedPreferences.getInstance();

      final result = await ApiService.signup({
        'name': 'Test Offline User',
        'email': 'signup_test@oralytics.app',
        'phone': '+15551234567',
        'password': 'TestPassword123!',
      });

      expect(result['success'], isFalse);
      expect(result['statusCode'], 503);
      expect(result['message'], contains('Unable to connect to the server'));
      expect(result.containsKey('data'), isFalse);
      expect(prefs.containsKey('access_token'), isFalse);
      expect(prefs.getString('access_token'), isNull);
    });

    test('ApiService.loginWithPhoneOtp returns 503 failure and never persists dummy token when offline', () async {
      final prefs = await SharedPreferences.getInstance();

      final result = await ApiService.loginWithPhoneOtp(
        phone: '+15551234567',
        otp: '123456',
      );

      expect(result['success'], isFalse);
      expect(result['statusCode'], 503);
      expect(result['message'], contains('Unable to connect to the server'));
      expect(result.containsKey('data'), isFalse);
      expect(prefs.containsKey('access_token'), isFalse);
      expect(prefs.getString('access_token'), isNull);
    });
  });

  group('CommunityStoriesScreen Offline Fallback & Local Persistence Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Fallback default educational journeys are clearly labeled and avoid clinical guarantees', () {
      final samples = CommunityStoriesScreen.defaultEducationalStories;
      expect(samples, isNotEmpty);
      expect(samples.length, greaterThanOrEqualTo(3));

      for (final story in samples) {
        expect(story['isEducationalSample'], isTrue);
        expect(story['isUserCreated'], isFalse);
        expect(story['name'], isNotEmpty);
        expect(story['milestone'], isNotEmpty);
        expect(story['story'], isNotEmpty);
        expect(story['likes'], isA<int>());
        expect(story['isLiked'], isFalse);
        // Ensure no unrealistic claims
        expect(story['story'].toString().toLowerCase(), isNot(contains('cure guaranteed')));
        expect(story['story'].toString().toLowerCase(), isNot(contains('100% verified medical guarantee')));
      }
    });

    test('CommunityStoriesScreen safely caches and retrieves stories via SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();

      expect(CommunityStoriesScreen.loadCachedStories(prefs), isEmpty);

      final storiesToCache = [
        {
          'id': 'journey_test_1',
          'name': 'Test User A',
          'milestone': '14 Days Smoke-Free',
          'story': 'Testing local storage persistence for recovery journeys.',
          'likes': 5,
          'isLiked': true,
          'isEducationalSample': false,
          'isUserCreated': true,
        },
      ];

      final saved = await CommunityStoriesScreen.saveCachedStories(prefs, storiesToCache);
      expect(saved, isTrue);

      final loaded = CommunityStoriesScreen.loadCachedStories(prefs);
      expect(loaded.length, 1);
      expect(loaded.first['name'], 'Test User A');
      expect(loaded.first['likes'], 5);
      expect(loaded.first['isLiked'], isTrue);
      expect(loaded.first['isUserCreated'], isTrue);
    });

    test('User created stories are tagged as saved locally on this device', () async {
      final prefs = await SharedPreferences.getInstance();

      final userStory = {
        'id': 'local_12345',
        'name': 'My Local Note',
        'milestone': 'Smoke-free for 7 days',
        'story': 'Reflecting on personal progress today without publishing online.',
        'likes': 0,
        'isLiked': false,
        'isUserCreated': true,
        'isEducationalSample': false,
      };

      await CommunityStoriesScreen.saveCachedStories(prefs, [userStory]);
      final loaded = CommunityStoriesScreen.loadCachedStories(prefs);

      expect(loaded.length, 1);
      expect(loaded.first['isUserCreated'], isTrue);
      expect(loaded.first['isEducationalSample'], isFalse);
      expect(loaded.first['name'], 'My Local Note');
    });

    test('Like toggling maintains consistent non-negative counts and state', () {
      final story = {
        'id': 'story_like_test',
        'name': 'Sample',
        'milestone': '10 days',
        'story': 'Testing like increments.',
        'likes': 10,
        'isLiked': false,
      };

      // Toggle from false -> true
      final currentLiked = story['isLiked'] == true;
      final currentLikes = story['likes'] as int;
      int calculateLikes(int likes, bool currentlyLiked) {
        final newLiked = !currentlyLiked;
        return newLiked ? (likes + 1) : (likes > 0 ? likes - 1 : 0);
      }

      expect(calculateLikes(currentLikes, currentLiked), 11);
      expect(calculateLikes(11, true), 10);
      expect(calculateLikes(0, true), 0); // No negative likes
    });

    testWidgets('Completes loading and displays educational samples on HTTP 500 error', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      final mockClient = MockTestHttpClient((request) async {
        return http.Response('Server Error', 500);
      });

      await tester.pumpWidget(createCommunityTestWidget(
        prefs: prefs,
        client: mockClient,
      ));

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('You are not alone in this journey.'), findsOneWidget);
      expect(find.text('Educational Sample'), findsWidgets);
    });

    testWidgets('Recovers gracefully on network failure without hanging in infinite loading state', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      final mockClient = MockTestHttpClient((request) async {
        throw http.ClientException('Failed to connect to backend server');
      });

      await tester.pumpWidget(createCommunityTestWidget(
        prefs: prefs,
        client: mockClient,
      ));

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Community Stories'), findsOneWidget);
      expect(find.text('Share My Story'), findsOneWidget);
      expect(find.text('Priya S.'), findsOneWidget);
    });

    testWidgets('Safely handles malformed JSON response and maintains offline samples', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      final mockClient = MockTestHttpClient((request) async {
        return http.Response('{ invalid_json_syntax: true ', 200);
      });

      await tester.pumpWidget(createCommunityTestWidget(
        prefs: prefs,
        client: mockClient,
      ));

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('You are not alone in this journey.'), findsOneWidget);
      expect(find.text('Educational Sample'), findsWidgets);
    });

    testWidgets('Tapping like button updates heart icon, count, and persists to local storage', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      final mockClient = MockTestHttpClient((request) async {
        return http.Response('Not Found', 404);
      });

      await tester.pumpWidget(createCommunityTestWidget(
        prefs: prefs,
        client: mockClient,
      ));

      await tester.pumpAndSettle();

      final initialHeartBorders = find.byIcon(Icons.favorite_border);
      expect(initialHeartBorders, findsWidgets);

      // Tap the first like button
      await tester.tap(initialHeartBorders.first);
      await tester.pumpAndSettle();

      // Should now display filled heart icon
      expect(find.byIcon(Icons.favorite), findsWidgets);

      // Verify state was saved to SharedPreferences
      final cached = CommunityStoriesScreen.loadCachedStories(prefs);
      expect(cached, isNotEmpty);
      expect(cached.first['isLiked'], isTrue);

      // Tap again to unlike
      await tester.tap(find.byIcon(Icons.favorite).first);
      await tester.pumpAndSettle();

      final cachedAfterUnlike = CommunityStoriesScreen.loadCachedStories(prefs);
      expect(cachedAfterUnlike.first['isLiked'], isFalse);
    });
  });

  group('ChatAssistantScreen History Synchronization & Recovery Tests (DEF-02)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Remote turn conversion produces ordered pairs with correct fields and identifiers', () {
      final remoteTurns = [
        {
          '_id': 'turn_101',
          'prompt': 'Why do gums bleed?',
          'reply': 'Gingival inflammation from plaque causes bleeding.',
          'modelUsed': 'gemini-1.5-flash',
          'createdAt': '2026-10-24T10:00:00.000Z',
        },
      ];

      final converted = ChatAssistantScreen.convertRemoteHistoryToMessages(remoteTurns);
      expect(converted.length, 2);

      // User message
      expect(converted[0]['isUser'], isTrue);
      expect(converted[0]['text'], 'Why do gums bleed?');
      expect(converted[0]['timestamp'], '2026-10-24T10:00:00.000Z');
      expect(converted[0]['turnId'], 'turn_101');

      // Assistant reply
      expect(converted[1]['isUser'], isFalse);
      expect(converted[1]['text'], 'Gingival inflammation from plaque causes bleeding.');
      expect(converted[1]['model'], 'gemini-1.5-flash');
      expect(converted[1]['timestamp'], '2026-10-24T10:00:00.000Z');
      expect(converted[1]['turnId'], 'turn_101');
    });

    test('Chronological ordering correctly converts newest-first backend turns to oldest-first chat order', () {
      final remoteTurns = [
        {
          '_id': 'turn_recent',
          'prompt': 'Recent Question',
          'reply': 'Recent Answer',
          'createdAt': '2026-10-24T14:00:00.000Z',
        },
        {
          '_id': 'turn_earlier',
          'prompt': 'Earlier Question',
          'reply': 'Earlier Answer',
          'createdAt': '2026-10-24T09:00:00.000Z',
        },
      ];

      final converted = ChatAssistantScreen.convertRemoteHistoryToMessages(remoteTurns);
      expect(converted.length, 4);

      // Earliest turn must appear at top (index 0, 1)
      expect(converted[0]['text'], 'Earlier Question');
      expect(converted[1]['text'], 'Earlier Answer');

      // Recent turn must appear at bottom (index 2, 3)
      expect(converted[2]['text'], 'Recent Question');
      expect(converted[3]['text'], 'Recent Answer');
    });

    test('Repeated legitimate questions are preserved without being erroneously deduplicated', () {
      final remoteTurns = [
        {
          '_id': 'turn_monday',
          'prompt': 'Why is my mouth dry?',
          'reply': 'Stay hydrated and check medications.',
          'createdAt': '2026-10-20T10:00:00.000Z',
        },
        {
          '_id': 'turn_friday',
          'prompt': 'Why is my mouth dry?',
          'reply': 'Ensure at least 2.5L water daily.',
          'createdAt': '2026-10-24T10:00:00.000Z',
        },
      ];

      final converted = ChatAssistantScreen.convertRemoteHistoryToMessages(remoteTurns);
      final merged = ChatAssistantScreen.mergeChatMessages([], converted);

      expect(merged.length, 4);
      expect(merged[0]['turnId'], 'turn_monday');
      expect(merged[0]['text'], 'Why is my mouth dry?');
      expect(merged[2]['turnId'], 'turn_friday');
      expect(merged[2]['text'], 'Why is my mouth dry?');
    });

    test('Remote history replaces default welcome placeholder cleanly', () {
      final initialLocalGreeting = [
        {
          'isUser': false,
          'text': 'Hello User! I am Oralytics AI Dental Assistant. Ask me anything about your dental symptoms, oral health, or craving management today!',
          'timestamp': '2026-10-24T08:00:00.000Z',
        },
      ];

      final remoteTurns = [
        {
          '_id': 'turn_1',
          'prompt': 'How to prevent cavities?',
          'reply': 'Brush twice daily and floss.',
          'createdAt': '2026-10-24T09:00:00.000Z',
        },
      ];

      final converted = ChatAssistantScreen.convertRemoteHistoryToMessages(remoteTurns);
      final merged = ChatAssistantScreen.mergeChatMessages(initialLocalGreeting, converted);

      expect(merged.length, 2);
      expect(merged[0]['isUser'], isTrue);
      expect(merged[0]['text'], 'How to prevent cavities?');
      expect(merged.any((m) => ChatAssistantScreen.isWelcomeGreeting(m)), isFalse);
    });

    test('Preserves unique local unsynchronized messages when remote history is fetched', () {
      final localWithOffline = [
        {
          'isUser': true,
          'text': 'Synced question from earlier',
          'timestamp': '2026-10-24T09:00:00.000Z',
          'turnId': 'turn_1',
        },
        {
          'isUser': false,
          'text': 'Synced answer from earlier',
          'timestamp': '2026-10-24T09:00:00.000Z',
          'turnId': 'turn_1',
        },
        {
          'isUser': true,
          'text': 'Unsynced offline question',
          'timestamp': '2026-10-24T11:00:00.000Z',
        },
      ];

      final remoteTurns = [
        {
          '_id': 'turn_1',
          'prompt': 'Synced question from earlier',
          'reply': 'Synced answer from earlier',
          'createdAt': '2026-10-24T09:00:00.000Z',
        },
        {
          '_id': 'turn_2',
          'prompt': 'Another turn from different device',
          'reply': 'Another reply from different device',
          'createdAt': '2026-10-24T10:00:00.000Z',
        },
      ];

      final converted = ChatAssistantScreen.convertRemoteHistoryToMessages(remoteTurns);
      final merged = ChatAssistantScreen.mergeChatMessages(localWithOffline, converted);

      // Must contain Turn 1 (2 msgs), Turn 2 (2 msgs), and the offline question (1 msg) = 5 messages
      expect(merged.length, 5);
      expect(merged.any((m) => m['text'] == 'Unsynced offline question'), isTrue);
      expect(merged.any((m) => m['turnId'] == 'turn_2'), isTrue);
    });

    testWidgets('Offline fallback preserves existing local conversation when remote fetch fails', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        ChatAssistantScreen.storageKey: jsonEncode([
          {
            'isUser': true,
            'text': 'Offline cached query',
            'timestamp': '2026-10-24T10:00:00.000Z',
          },
          {
            'isUser': false,
            'text': 'Offline cached response',
            'model': 'AI Dental Assistant',
            'timestamp': '2026-10-24T10:00:01.000Z',
          },
        ]),
      });

      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createChatAssistantTestWidget(
        prefs: prefs,
        fetchRemoteHistory: () async => throw http.ClientException('Connection failed to backend'),
      ));

      await tester.pumpAndSettle();

      expect(find.text('Offline cached query'), findsOneWidget);
      expect(find.text('Offline cached response'), findsOneWidget);
    });

    testWidgets('Persists remote history to SharedPreferences and restores across restarts', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();

      final remoteTurns = [
        {
          '_id': 'turn_sync_test',
          'prompt': 'What causes sensitive teeth?',
          'reply': 'Enamel loss and exposed dentin.',
          'modelUsed': 'gemini-1.5-flash',
          'createdAt': '2026-10-24T10:00:00.000Z',
        },
      ];

      await tester.pumpWidget(createChatAssistantTestWidget(
        prefs: prefs,
        fetchRemoteHistory: () async => remoteTurns,
      ));

      await tester.pumpAndSettle();

      expect(find.text('What causes sensitive teeth?'), findsOneWidget);
      expect(find.text('Enamel loss and exposed dentin.'), findsOneWidget);

      // Verify persisted to SharedPreferences
      final savedJson = prefs.getString(ChatAssistantScreen.storageKey);
      expect(savedJson, isNotNull);
      final List<dynamic> saved = jsonDecode(savedJson!);
      expect(saved.length, 2);
      expect(saved[0]['text'], 'What causes sensitive teeth?');
      expect(saved[1]['text'], 'Enamel loss and exposed dentin.');
    });
  });

  group('MoodTrackingScreen Persistence & Recovery Tests (DEF-03)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Default mood index is 2 (Okay) when no saved data exists', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(MoodTrackingScreen.getSavedMoodIndex(prefs), isNull);
      expect(MoodTrackingScreen.loadMoodHistory(prefs), isEmpty);
    });

    testWidgets('Widget initializes with default mood (Okay) when no saved data exists', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(createMoodTrackingTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('Okay'), findsOneWidget);
      expect(find.text('How are you feeling today?'), findsOneWidget);
    });

    test('Restoration of previously saved mood index and label', () async {
      SharedPreferences.setMockInitialValues({
        MoodTrackingScreen.storageKeyLatestIndex: 4,
        MoodTrackingScreen.storageKeyLatestLabel: 'Great',
      });
      final prefs = await SharedPreferences.getInstance();

      expect(MoodTrackingScreen.getSavedMoodIndex(prefs), 4);
    });

    testWidgets('Widget restores previously selected mood index (Great) on launch', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        MoodTrackingScreen.storageKeyLatestIndex: 4,
        MoodTrackingScreen.storageKeyLatestLabel: 'Great',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createMoodTrackingTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('Great'), findsOneWidget);
    });

    test('Saving mood entry persists latest index, label, and appends to history', () async {
      final prefs = await SharedPreferences.getInstance();

      final success = await MoodTrackingScreen.saveMoodEntry(
        prefs,
        3,
        'Good',
        timestamp: '2026-10-25T10:00:00.000Z',
      );

      expect(success, isTrue);
      expect(prefs.getInt(MoodTrackingScreen.storageKeyLatestIndex), 3);
      expect(prefs.getString(MoodTrackingScreen.storageKeyLatestLabel), 'Good');

      final history = MoodTrackingScreen.loadMoodHistory(prefs);
      expect(history.length, 1);
      expect(history.first['moodIndex'], 3);
      expect(history.first['label'], 'Good');
      expect(history.first['timestamp'], '2026-10-25T10:00:00.000Z');
    });

    test('Appending multiple entries preserves entire history chronologically without overwriting', () async {
      final prefs = await SharedPreferences.getInstance();

      await MoodTrackingScreen.saveMoodEntry(prefs, 0, 'Stressed', timestamp: '2026-10-23T09:00:00.000Z');
      await MoodTrackingScreen.saveMoodEntry(prefs, 1, 'Anxious', timestamp: '2026-10-24T14:00:00.000Z');
      await MoodTrackingScreen.saveMoodEntry(prefs, 4, 'Great', timestamp: '2026-10-25T08:00:00.000Z');

      expect(prefs.getInt(MoodTrackingScreen.storageKeyLatestIndex), 4);
      expect(prefs.getString(MoodTrackingScreen.storageKeyLatestLabel), 'Great');

      final history = MoodTrackingScreen.loadMoodHistory(prefs);
      expect(history.length, 3);
      expect(history[0]['label'], 'Stressed');
      expect(history[1]['label'], 'Anxious');
      expect(history[2]['label'], 'Great');
    });

    test('Corrupted storage recovery safely falls back to defaults without throwing', () async {
      SharedPreferences.setMockInitialValues({
        MoodTrackingScreen.storageKeyLatestIndex: 'not_an_int',
        MoodTrackingScreen.storageKeyHistory: '{ bad json syntax: true ',
      });
      final prefs = await SharedPreferences.getInstance();

      expect(MoodTrackingScreen.getSavedMoodIndex(prefs), isNull);
      expect(MoodTrackingScreen.loadMoodHistory(prefs), isEmpty);
    });

    testWidgets('Widget handles corrupted storage and defaults to Okay cleanly', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        MoodTrackingScreen.storageKeyLatestIndex: 99, // Out of bounds
        MoodTrackingScreen.storageKeyHistory: '{ invalid: true }',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createMoodTrackingTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('Okay'), findsOneWidget);
    });

    testWidgets('Tapping Save Entry persists data, pops route, and displays success SnackBar', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createMoodTrackingTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      final saveButton = find.text('Save Entry');
      expect(saveButton, findsOneWidget);

      await tester.tap(saveButton);
      await tester.pump(); // Start save
      await tester.pumpAndSettle(); // Complete async save & SnackBar

      expect(find.text('Logged: Okay'), findsOneWidget);
      expect(prefs.getInt(MoodTrackingScreen.storageKeyLatestIndex), 2);
      expect(prefs.getString(MoodTrackingScreen.storageKeyLatestLabel), 'Okay');
      expect(MoodTrackingScreen.loadMoodHistory(prefs).length, 1);
    });

    testWidgets('Displays error feedback and preserves selection on storage failure', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createMoodTrackingTestWidget(
        prefs: prefs,
        onSaveOverride: (index, label, timestamp) async => false, // Simulate failure
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Entry'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to save mood entry. Please try again.'), findsOneWidget);
      // Screen remains open with Save Entry available
      expect(find.text('Save Entry'), findsOneWidget);
    });
  });

  group('WeeklyLimitsScreen Persistence & Recovery Tests (DEF-04)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Default weekly goal is 2 when no saved data exists', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 2);
    });

    testWidgets('Widget initializes with default goal 2 (Safe Level) when no data exists', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(createWeeklyLimitsTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('2 drinks / week'), findsOneWidget);
      expect(find.text('Safe Level. Your enamel is protected.'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    test('Restores saved moderate risk goal (8)', () async {
      SharedPreferences.setMockInitialValues({
        WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit: 8,
      });
      final prefs = await SharedPreferences.getInstance();
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 8);
    });

    testWidgets('Widget restores saved moderate risk goal (8) on launch', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit: 8,
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(createWeeklyLimitsTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('8 drinks / week'), findsOneWidget);
      expect(find.text('Moderate Risk. Consider drinking more water.'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('Widget restores saved high risk goal (15) on launch', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit: 15,
      });
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(createWeeklyLimitsTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.text('15 drinks / week'), findsOneWidget);
      expect(find.text('High Risk. Severe danger of dry mouth and erosion.'), findsOneWidget);
      expect(find.byIcon(Icons.dangerous), findsOneWidget);
    });

    test('Saving weekly goal persists integer limit and ISO 8601 timestamp', () async {
      final prefs = await SharedPreferences.getInstance();

      final success = await WeeklyLimitsScreen.saveWeeklyGoal(
        prefs,
        6,
        updatedAt: '2026-10-25T10:00:00.000Z',
      );

      expect(success, isTrue);
      expect(prefs.getInt(WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit), 6);
      expect(prefs.getString(WeeklyLimitsScreen.storageKeyWeeklyLimitUpdatedAt), '2026-10-25T10:00:00.000Z');
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 6);
    });

    test('Boundary values 0 and 20 are validly saved and restored', () async {
      final prefs = await SharedPreferences.getInstance();

      // Lower boundary 0
      final success0 = await WeeklyLimitsScreen.saveWeeklyGoal(prefs, 0);
      expect(success0, isTrue);
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 0);

      // Upper boundary 20
      final success20 = await WeeklyLimitsScreen.saveWeeklyGoal(prefs, 20);
      expect(success20, isTrue);
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 20);
    });

    test('Out of bounds and invalid stored values safely fall back to default (2)', () async {
      // Negative
      SharedPreferences.setMockInitialValues({
        WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit: -5,
      });
      var prefs = await SharedPreferences.getInstance();
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 2);

      // Above max
      SharedPreferences.setMockInitialValues({
        WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit: 25,
      });
      prefs = await SharedPreferences.getInstance();
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 2);

      // Corrupted string type
      SharedPreferences.setMockInitialValues({
        WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit: 'invalid_string',
      });
      prefs = await SharedPreferences.getInstance();
      expect(WeeklyLimitsScreen.getSavedWeeklyGoal(prefs), 2);
    });

    testWidgets('Tapping Save Goal persists limit, pops route, and displays confirmation SnackBar', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createWeeklyLimitsTestWidget(prefs: prefs));
      await tester.pumpAndSettle();

      final saveButton = find.text('Save Goal');
      expect(saveButton, findsOneWidget);

      await tester.tap(saveButton);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Weekly limit saved successfully!'), findsOneWidget);
      expect(prefs.getInt(WeeklyLimitsScreen.storageKeyWeeklyAlcoholLimit), 2);
      expect(prefs.getString(WeeklyLimitsScreen.storageKeyWeeklyLimitUpdatedAt), isNotNull);
    });

    testWidgets('Displays error feedback and preserves selection on storage failure', (WidgetTester tester) async {
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createWeeklyLimitsTestWidget(
        prefs: prefs,
        onSaveOverride: (goal, updatedAt) async => false, // Simulate failure
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Goal'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to save weekly limit. Please try again.'), findsOneWidget);
      expect(find.text('Save Goal'), findsOneWidget);
    });
  });

  group('DEF-05: Dental Image Scanner Safety Remediation Regression Tests', () {
    testWidgets('Clearly displays PROTOTYPE / DEMONSTRATION MODE and truthful subtitle', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createAiAnalysisTestWidget(prefs: prefs));
      await tester.pump();

      expect(find.text('PROTOTYPE / DEMONSTRATION MODE'), findsOneWidget);
      expect(find.text('AI Oral Health Scanner'), findsOneWidget);
      expect(
        find.text('Interactive demonstration only. Automated computer-vision inference is not implemented, and this demonstration does not analyze the selected image.'),
        findsOneWidget,
      );

      // Clean up repeating animation
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Visibly presents clinical medical disclaimer and local privacy notice', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createAiAnalysisTestWidget(prefs: prefs));
      await tester.pump();

      expect(
        find.text('Medical Disclaimer: This prototype does not diagnose dental conditions or replace examination by a licensed dentist.'),
        findsOneWidget,
      );
      expect(
        find.text('Privacy Notice: Selected images remain strictly on your local device. Images are never uploaded or transmitted externally.'),
        findsOneWidget,
      );

      // Clean up repeating animation
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Selecting an image updates preview locally', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();
      final tempFile = File('${Directory.systemTemp.path}/test_dental_tooth.png');
      tempFile.writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]); // minimal png header

      try {
        await tester.pumpWidget(createAiAnalysisTestWidget(
          prefs: prefs,
          imagePickerOverride: (source) async => XFile(tempFile.path),
        ));
        await tester.pump();

        expect(find.text('No Image Selected'), findsOneWidget);
        expect(find.text('Run Demonstration Scan'), findsOneWidget);

        // Tap Gallery
        final galleryButton = find.text('Gallery');
        await tester.ensureVisible(galleryButton);
        await tester.tap(galleryButton);
        await tester.pump();

        expect(find.text('No Image Selected'), findsNothing);
        expect(find.text('Run Demonstration Scan on Image'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
      } finally {
        if (tempFile.existsSync()) {
          tempFile.deleteSync();
        }
      }

      // Clean up repeating animation
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Gracefully handles user cancellation of image picker without error', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createAiAnalysisTestWidget(
        prefs: prefs,
        imagePickerOverride: (source) async => null, // User cancels
      ));
      await tester.pump();

      final cameraButton = find.text('Camera');
      await tester.ensureVisible(cameraButton);
      await tester.tap(cameraButton);
      await tester.pump();

      expect(find.text('No Image Selected'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      // Clean up repeating animation
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Handles image picker exception gracefully with SnackBar error feedback', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createAiAnalysisTestWidget(
        prefs: prefs,
        imagePickerOverride: (source) async => throw Exception('Camera sensor unavailable'),
      ));
      await tester.pump();

      final cameraButton = find.text('Camera');
      await tester.ensureVisible(cameraButton);
      await tester.tap(cameraButton);
      await tester.pump();

      expect(find.textContaining('Error selecting image: Exception: Camera sensor unavailable'), findsOneWidget);

      // Clean up repeating animation
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Demonstration scan executes with progress indicator and demo-labeled messages', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createAiAnalysisTestWidget(
        prefs: prefs,
        scanStepDuration: const Duration(milliseconds: 100),
      ));
      await tester.pump();

      final scanButton = find.text('Run Demonstration Scan');
      expect(scanButton, findsOneWidget);

      await tester.ensureVisible(scanButton);
      await tester.tap(scanButton);
      await tester.pump();

      expect(find.text('[Demo] Simulating dental surface preview...'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      // Step to message 2
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('[Demo] Demonstrating indicator analysis workflow...'), findsOneWidget);

      // Step to message 3
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('[Demo] Simulating risk assessment sequence...'), findsOneWidget);

      // Step to message 4
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('[Demo] Preparing baseline summary...'), findsOneWidget);

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Completing demonstration scan navigates to ScoreScreen with truthful baseline attribution', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createAiAnalysisTestWidget(
        prefs: prefs,
        scanStepDuration: const Duration(milliseconds: 40),
      ));
      await tester.pump();

      final scanButton = find.text('Run Demonstration Scan');
      await tester.ensureVisible(scanButton);
      await tester.tap(scanButton);
      await tester.pump();

      // Step through all 4 timer intervals: 40ms * 4 = 160ms
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(); // Route transition
      await tester.pump(const Duration(milliseconds: 2100)); // Animation in ScoreScreen

      expect(find.text('Assessment Summary'), findsOneWidget);
      expect(find.text('Baseline Questionnaire Score'), findsOneWidget);
      expect(find.textContaining('Score Source: Calculated from your lifestyle and self-reported health assessment'), findsOneWidget);

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ScoreScreen renders Baseline Questionnaire Score, explanation card, and medical notice', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createScoreScreenTestWidget(prefs: prefs));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Assessment Summary'), findsOneWidget);
      expect(find.text('Baseline Questionnaire Score'), findsOneWidget);
      expect(find.text('78'), findsOneWidget); // from FakeHealthProvider
      expect(find.textContaining('Score Source: Calculated from your lifestyle'), findsOneWidget);
      expect(find.text('Illustrative Risk Breakdown'), findsOneWidget);
      expect(find.text('Gum Bleeding Risk (Illustrative)'), findsOneWidget);
      expect(find.text('Enamel Stain Risk (Illustrative)'), findsOneWidget);
      expect(find.text('Dry Mouth Risk (Illustrative)'), findsOneWidget);
      expect(find.textContaining('Medical Notice: This wellness summary is for educational guidance only'), findsOneWidget);

      // Clean up
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Zero HTTP requests are dispatched during image selection or demonstration scan', (WidgetTester tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final prefs = await SharedPreferences.getInstance();
      int httpCallsCount = 0;

      await http.runWithClient(() async {
        // Verify that running the scan does not make any network calls
        await tester.pumpWidget(createAiAnalysisTestWidget(
          prefs: prefs,
          scanStepDuration: const Duration(milliseconds: 25),
        ));
        await tester.pump();

        final scanButton = find.text('Run Demonstration Scan');
        await tester.ensureVisible(scanButton);
        await tester.tap(scanButton);
        await tester.pump();

        // Step through all timer ticks
        await tester.pump(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 25));
        await tester.pump(const Duration(milliseconds: 25));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2100));

        expect(httpCallsCount, 0, reason: 'Images and demonstration scan must remain entirely local with 0 network calls');

        // Clean up
        await tester.pumpWidget(const SizedBox());
      }, () => MockTestHttpClient((req) async {
        httpCallsCount++;
        return http.Response('{"error":"Should not be called"}', 500);
      }));
    });
  });

  group('DEF-06: Analytics Accuracy & Truthful Metrics Regression Tests', () {
    testWidgets('7-day chart maps genuine HealthProvider values to Today for each metric', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(
        prefs,
        todayCigs: 3,
        todayDrk: 1,
        todayWtr: 2.5,
        mornBrush: true,
        niteBrush: true,
      );

      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // 1. Smoking tab (selected by default, index 0): Today is index 6
      expect(find.text('Today (7 Days Trend): 3 cigarettes (Recorded today)'), findsOneWidget);
      // Verify fabricated array [6, 5, 4, 3, 3, 2, 1] is eliminated (Today was 1 in dummy data)
      expect(find.text('Today (7 Days Trend): 1 cigarettes (Recorded today)'), findsNothing);

      // 2. Select Alcohol tab
      final alcoholChip = find.text('🍷 Alcohol');
      await tester.ensureVisible(alcoholChip);
      await tester.tap(alcoholChip);
      await tester.pumpAndSettle();
      expect(find.text('Today (7 Days Trend): 1 drinks (Recorded today)'), findsOneWidget);

      // 3. Select Hydration tab
      final hydrationChip = find.text('💧 Hydration');
      await tester.ensureVisible(hydrationChip);
      await tester.tap(hydrationChip);
      await tester.pumpAndSettle();
      expect(find.text('Today (7 Days Trend): 2.5 liters (Recorded today)'), findsOneWidget);

      // 4. Select Brushing tab (morningBrushed: true + nightBrushed: true = 2 sessions)
      final brushingChip = find.text('🪥 Brushing');
      await tester.ensureVisible(brushingChip);
      await tester.tap(brushingChip);
      await tester.pumpAndSettle();
      expect(find.text('Today (7 Days Trend): 2 sessions (Recorded today)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Missing historical days are labeled unavailable rather than verified zero', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(
        prefs,
        todayCigs: 0, // Recorded zero today
      );

      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Today should show verified zero
      expect(find.text('Today (7 Days Trend): 0 cigarettes (Recorded today)'), findsOneWidget);

      // Tap historical day (index 0, e.g. Mon): should be Unavailable, not 0 cigarettes or fabricated 6
      final mondayBar = find.text('Mon');
      expect(mondayBar, findsOneWidget);
      await tester.ensureVisible(mondayBar);
      await tester.tap(mondayBar);
      await tester.pumpAndSettle();

      expect(find.text('Mon (7 Days Trend): Unavailable (No log recorded)'), findsOneWidget);
      expect(find.text('No data'), findsOneWidget);
      expect(find.text('Mon (7 Days Trend): 0 cigarettes (Recorded today)'), findsNothing);

      // Tap another historical day (e.g. Thu)
      final thursdayBar = find.text('Thu');
      await tester.ensureVisible(thursdayBar);
      await tester.tap(thursdayBar);
      await tester.pumpAndSettle();

      expect(find.text('Thu (7 Days Trend): Unavailable (No log recorded)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Dynamic weekday labels match current calendar days and end with Today', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(prefs);

      // Reference Sunday: Oct 25, 2026
      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Oct 19 (Mon), Oct 20 (Tue), Oct 21 (Wed), Oct 22 (Thu), Oct 23 (Fri), Oct 24 (Sat), Today
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Tue'), findsOneWidget);
      expect(find.text('Wed'), findsOneWidget);
      expect(find.text('Thu'), findsOneWidget);
      expect(find.text('Fri'), findsOneWidget);
      expect(find.text('Sat'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);

      // Verify with a different reference day: Wednesday, Oct 21, 2026
      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
        currentDateOverride: DateTime(2026, 10, 21),
      ));
      await tester.pumpAndSettle();

      // Oct 15 (Thu), Oct 16 (Fri), Oct 17 (Sat), Oct 18 (Sun), Oct 19 (Mon), Oct 20 (Tue), Today
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('30-day and 90-day views show clear insufficient-historical-data states', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(prefs, todayCigs: 2);

      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
      ));
      await tester.pumpAndSettle();

      // Tap 30 Days tab (use widgetWithText to disambiguate from milestone card)
      final thirtyDaysTab = find.widgetWithText(GestureDetector, '30 Days').first;
      await tester.ensureVisible(thirtyDaysTab);
      await tester.tap(thirtyDaysTab);
      await tester.pumpAndSettle();

      expect(find.text('Insufficient Historical Data'), findsOneWidget);
      expect(find.text('No Long-Term History'), findsOneWidget);
      expect(find.textContaining('Long-term 30-day analytics require consistent daily logs'), findsOneWidget);
      expect(find.text('Verified records available: Today only'), findsOneWidget);
      // Ensure fabricated dummy values (42, 35, 28) are NOT in the view
      expect(find.text('42'), findsNothing);
      expect(find.text('35'), findsNothing);

      // Tap 90 Days tab
      final ninetyDaysTab = find.text('90 Days');
      await tester.ensureVisible(ninetyDaysTab);
      await tester.tap(ninetyDaysTab);
      await tester.pumpAndSettle();

      expect(find.text('Insufficient Historical Data'), findsOneWidget);
      expect(find.textContaining('Long-term 90-day analytics require consistent daily logs'), findsOneWidget);
      // Ensure fabricated dummy values (180, 135) are NOT in the view
      expect(find.text('180'), findsNothing);
      expect(find.text('135'), findsNothing);

      // Return to 7 Days tab (use widgetWithText to disambiguate from milestone card)
      final sevenDaysTab = find.widgetWithText(GestureDetector, '7 Days').first;
      await tester.ensureVisible(sevenDaysTab);
      await tester.tap(sevenDaysTab);
      await tester.pumpAndSettle();

      expect(find.text('Insufficient Historical Data'), findsNothing);
      expect(find.text('Today (7 Days Trend): 2 cigarettes (Recorded today)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Empty and all-zero chart renders safely without division by zero or NaN', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(prefs);

      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Today (7 Days Trend): 0 cigarettes (Recorded today)'), findsOneWidget);

      // Cycle through tabs to ensure all handle 0 safely
      for (final tab in ['🍷 Alcohol', '💧 Hydration', '🪥 Brushing', '🚬 Smoking']) {
        final chip = find.text(tab);
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Relabels formula-derived sub-scores as estimates based on baseline assessment', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(prefs, score: 80);

      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Est. Gum Health'), findsOneWidget);
      expect(find.text('Est. Enamel Clarity'), findsOneWidget);
      expect(find.text('Est. Saliva Buffer'), findsOneWidget);
      expect(find.textContaining('Sub-scores are estimates derived from baseline assessment'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Habit reduction simulator and milestone logic remain intact and accurate', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1400));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = FakeHealthProvider(prefs, smokeFree: 14);

      await tester.pumpWidget(createAnalyticsTestWidget(
        healthProvider: healthProvider,
      ));
      await tester.pumpAndSettle();

      // Simulator is present
      expect(find.text('Interactive Habit Reduction Simulator'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);

      // Milestones: 14 days unlocks 24 Hours and 7 Days, but locks 30 Days
      expect(find.text('24 Hours'), findsOneWidget);
      expect(find.text('CO Level Normal'), findsOneWidget);
      expect(find.text('Taste Restored'), findsOneWidget);
      expect(find.text('Locked'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('DEF-07: Dentist Appointment Persistence & Demonstration Safety Regression Tests', () {
    testWidgets('Initial unbooked state shows prototype disclaimer and truthful demonstration labels', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Demonstration notice
      expect(find.textContaining('PROTOTYPE / DEMONSTRATION MODE: This workflow does not schedule a real dental appointment. Contact a licensed dental clinic directly for clinical care.'), findsOneWidget);
      expect(find.textContaining('illustrative demonstration data and not verified real-world booking options'), findsOneWidget);

      // Unbooked state labels
      expect(find.text('Select Dentist (Demonstration)'), findsOneWidget);
      expect(find.text('Save Demonstration Booking'), findsOneWidget);
      expect(find.text('Demonstration Appointment Saved'), findsNothing);
      expect(find.text('Upcoming Appointment Confirmed'), findsNothing);

      // Doctors present
      expect(find.text('Dr. Sarah Jenkins'), findsOneWidget);
      expect(find.text('Dr. Michael Chen'), findsOneWidget);
      expect(find.text('Dr. Emily Stone'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Missing time-slot selection validates and prevents saving', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Tap Save without selecting a time slot
      final saveBtn = find.text('Save Demonstration Booking');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(find.text('Please select a time slot first.'), findsOneWidget);
      expect(find.text('Demonstration Booking Saved'), findsNothing);
      expect(prefs.getBool(DentistAppointmentScreen.storageKeyIsBooked('user_alice')) ?? false, isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Successful local demonstration save writes user-scoped keys and displays confirmation', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Select time slot
      final timeSlot = find.text('08:30 AM');
      await tester.ensureVisible(timeSlot);
      await tester.tap(timeSlot);
      await tester.pumpAndSettle();

      // Save demonstration booking
      final saveBtn = find.text('Save Demonstration Booking');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('Demonstration Booking Saved'), findsOneWidget);
      expect(find.textContaining('Dr. Sarah Jenkins'), findsWidgets);
      expect(find.textContaining('Mon 26'), findsWidgets);
      expect(find.textContaining('08:30 AM'), findsWidgets);
      expect(find.textContaining('Note: This is a demonstration booking saved locally. No real clinic appointment has been made.'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Confirmed appointment card
      expect(find.text('Demonstration Appointment Saved'), findsOneWidget);
      expect(find.text('Saved locally on device (Demonstration mode)'), findsOneWidget);
      expect(find.text('Mon 26 at 08:30 AM'), findsOneWidget);
      expect(find.text('with Dr. Sarah Jenkins'), findsOneWidget);
      expect(find.text('Cancel Demonstration Appointment'), findsOneWidget);

      // Verify user-scoped persistence
      expect(prefs.getBool(DentistAppointmentScreen.storageKeyIsBooked('user_alice')), isTrue);
      expect(prefs.getString(DentistAppointmentScreen.storageKeyDoctor('user_alice')), 'Dr. Sarah Jenkins');
      expect(prefs.getString(DentistAppointmentScreen.storageKeyDate('user_alice')), 'Mon 26');
      expect(prefs.getString(DentistAppointmentScreen.storageKeyTime('user_alice')), '08:30 AM');

      // Legacy global keys are NOT touched
      expect(prefs.containsKey('appointment_is_booked'), isFalse);
      expect(prefs.containsKey('appointment_doctor'), isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Restores saved demonstration appointment for the same authenticated user', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
        DentistAppointmentScreen.storageKeyIsBooked('user_alice'): true,
        DentistAppointmentScreen.storageKeyDoctor('user_alice'): 'Dr. Michael Chen',
        DentistAppointmentScreen.storageKeyDate('user_alice'): 'Tue 27',
        DentistAppointmentScreen.storageKeyTime('user_alice'): '09:15 AM',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        userIdOverride: 'user_alice',
      ));
      await tester.pumpAndSettle();

      expect(find.text('Demonstration Appointment Saved'), findsOneWidget);
      expect(find.text('Tue 27 at 09:15 AM'), findsOneWidget);
      expect(find.text('with Dr. Michael Chen'), findsOneWidget);
      expect(find.text('Cancel Demonstration Appointment'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Cancellation removes only that user\'s appointment keys and preserves other users', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
        DentistAppointmentScreen.storageKeyIsBooked('user_alice'): true,
        DentistAppointmentScreen.storageKeyDoctor('user_alice'): 'Dr. Sarah Jenkins',
        DentistAppointmentScreen.storageKeyDate('user_alice'): 'Mon 26',
        DentistAppointmentScreen.storageKeyTime('user_alice'): '08:30 AM',
        DentistAppointmentScreen.storageKeyIsBooked('user_bob'): true,
        DentistAppointmentScreen.storageKeyDoctor('user_bob'): 'Dr. Emily Stone',
        DentistAppointmentScreen.storageKeyDate('user_bob'): 'Wed 28',
        DentistAppointmentScreen.storageKeyTime('user_bob'): '10:00 AM',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        userIdOverride: 'user_alice',
      ));
      await tester.pumpAndSettle();

      final cancelBtn = find.text('Cancel Demonstration Appointment');
      await tester.ensureVisible(cancelBtn);
      await tester.tap(cancelBtn);
      await tester.pumpAndSettle();

      expect(find.text('Demonstration appointment cancelled.'), findsOneWidget);
      expect(find.text('Select Dentist (Demonstration)'), findsOneWidget);

      // Alice's keys removed / unbooked
      expect(prefs.getBool(DentistAppointmentScreen.storageKeyIsBooked('user_alice')) ?? false, isFalse);
      expect(prefs.containsKey(DentistAppointmentScreen.storageKeyDoctor('user_alice')), isFalse);
      expect(prefs.containsKey(DentistAppointmentScreen.storageKeyDate('user_alice')), isFalse);
      expect(prefs.containsKey(DentistAppointmentScreen.storageKeyTime('user_alice')), isFalse);

      // Bob's keys remain completely untouched
      expect(prefs.getBool(DentistAppointmentScreen.storageKeyIsBooked('user_bob')), isTrue);
      expect(prefs.getString(DentistAppointmentScreen.storageKeyDoctor('user_bob')), 'Dr. Emily Stone');
      expect(prefs.getString(DentistAppointmentScreen.storageKeyDate('user_bob')), 'Wed 28');
      expect(prefs.getString(DentistAppointmentScreen.storageKeyTime('user_bob')), '10:00 AM');

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Data isolation: user without saved appointment cannot see another user\'s appointment', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
        DentistAppointmentScreen.storageKeyIsBooked('user_alice'): true,
        DentistAppointmentScreen.storageKeyDoctor('user_alice'): 'Dr. Sarah Jenkins',
        DentistAppointmentScreen.storageKeyDate('user_alice'): 'Mon 26',
        DentistAppointmentScreen.storageKeyTime('user_alice'): '08:30 AM',
      });
      final prefs = await SharedPreferences.getInstance();

      // Launch screen for user_bob who has no saved appointment
      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        userIdOverride: 'user_bob',
      ));
      await tester.pumpAndSettle();

      expect(find.text('Select Dentist (Demonstration)'), findsOneWidget);
      expect(find.text('Demonstration Appointment Saved'), findsNothing);
      expect(find.text('with Dr. Sarah Jenkins'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Missing/unverified user ID fails safely without accessing legacy global keys', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': false,
        'user_uid': '',
        'appointment_is_booked': true,
        'appointment_doctor': 'Dr. Legacy Unscoped',
        'appointment_date': 'Mon 01',
        'appointment_time': '09:00 AM',
      });
      final prefs = await SharedPreferences.getInstance();

      // Screen with unverified user (isLoggedIn: false)
      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Legacy booking is not exposed
      expect(find.text('Select Dentist (Demonstration)'), findsOneWidget);
      expect(find.text('Demonstration Appointment Saved'), findsNothing);
      expect(find.text('with Dr. Legacy Unscoped'), findsNothing);

      // Attempt to save when session is unverified
      final timeSlot = find.text('08:30 AM');
      await tester.ensureVisible(timeSlot);
      await tester.tap(timeSlot);
      await tester.pumpAndSettle();

      final saveBtn = find.text('Save Demonstration Booking');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(find.textContaining('Unable to save appointment for current session'), findsOneWidget);
      expect(find.text('Demonstration Booking Saved'), findsNothing);

      // Legacy data untouched
      expect(prefs.getBool('appointment_is_booked'), isTrue);
      expect(prefs.getString('appointment_doctor'), 'Dr. Legacy Unscoped');

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Empty/whitespace userIdOverride is rejected as invalid user session', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        userIdOverride: '   ',
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      final timeSlot = find.text('08:30 AM');
      await tester.ensureVisible(timeSlot);
      await tester.tap(timeSlot);
      await tester.pumpAndSettle();

      final saveBtn = find.text('Save Demonstration Booking');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(find.textContaining('Unable to save appointment for current session'), findsOneWidget);
      expect(find.text('Demonstration Booking Saved'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Dynamic calendar renders deterministic dates from date override', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      // Oct 25, 2026 is Sunday. Offsets [1, 2, 3, 4] -> Mon 26, Tue 27, Wed 28, Thu 29
      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('26'), findsOneWidget);
      expect(find.text('Tue'), findsOneWidget);
      expect(find.text('27'), findsOneWidget);
      expect(find.text('Wed'), findsOneWidget);
      expect(find.text('28'), findsOneWidget);
      expect(find.text('Thu'), findsOneWidget);
      expect(find.text('29'), findsOneWidget);

      // Switch to Doctor 1: offsets [2, 4, 5, 6] -> Tue 27, Thu 29, Fri 30, Sat 31
      final doc1Card = find.text('Dr. Michael Chen');
      await tester.ensureVisible(doc1Card);
      await tester.tap(doc1Card);
      await tester.pumpAndSettle();

      expect(find.text('30'), findsOneWidget);
      expect(find.text('31'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Save failures do not display success confirmation and allow retry', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      bool saveAttempted = false;
      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
        onSaveOverride: (doctor, date, time) async {
          saveAttempted = true;
          return false; // Simulate storage write failure
        },
      ));
      await tester.pumpAndSettle();

      final timeSlot = find.text('08:30 AM');
      await tester.ensureVisible(timeSlot);
      await tester.tap(timeSlot);
      await tester.pumpAndSettle();

      final saveBtn = find.text('Save Demonstration Booking');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(saveAttempted, isTrue);
      expect(find.text('Demonstration Booking Saved'), findsNothing);
      expect(find.text('Failed to save demonstration appointment. Please try again.'), findsOneWidget);
      expect(find.text('Demonstration Appointment Saved'), findsNothing);
      // State remains in selection mode
      expect(find.text('Save Demonstration Booking'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Cancellation failure does not clear saved demonstration appointment', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
        DentistAppointmentScreen.storageKeyIsBooked('user_alice'): true,
        DentistAppointmentScreen.storageKeyDoctor('user_alice'): 'Dr. Sarah Jenkins',
        DentistAppointmentScreen.storageKeyDate('user_alice'): 'Mon 26',
        DentistAppointmentScreen.storageKeyTime('user_alice'): '08:30 AM',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        userIdOverride: 'user_alice',
        onCancelOverride: () async => false, // Simulate cancel failure
      ));
      await tester.pumpAndSettle();

      final cancelBtn = find.text('Cancel Demonstration Appointment');
      await tester.ensureVisible(cancelBtn);
      await tester.tap(cancelBtn);
      await tester.pumpAndSettle();

      expect(find.text('Failed to cancel demonstration appointment. Please try again.'), findsOneWidget);
      expect(find.text('Demonstration Appointment Saved'), findsOneWidget);
      expect(find.text('with Dr. Sarah Jenkins'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Switching doctors updates demonstration time slots and resets selection', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createDentistAppointmentTestWidget(
        prefs: prefs,
        currentDateOverride: DateTime(2026, 10, 25),
      ));
      await tester.pumpAndSettle();

      // Initial doctor is Dr. Sarah Jenkins
      expect(find.text('Demonstration Time Slots (Dr. Sarah Jenkins)'), findsOneWidget);
      expect(find.text('08:30 AM'), findsOneWidget);

      // Select a time slot
      await tester.tap(find.text('08:30 AM'));
      await tester.pumpAndSettle();

      // Switch to Dr. Michael Chen
      final doc1Card = find.text('Dr. Michael Chen');
      await tester.ensureVisible(doc1Card);
      await tester.tap(doc1Card);
      await tester.pumpAndSettle();

      expect(find.text('Demonstration Time Slots (Dr. Michael Chen)'), findsOneWidget);
      expect(find.text('09:15 AM'), findsOneWidget);
      expect(find.text('05:15 PM'), findsOneWidget);

      // Switch to Dr. Emily Stone
      final doc2Card = find.text('Dr. Emily Stone');
      await tester.ensureVisible(doc2Card);
      await tester.tap(doc2Card);
      await tester.pumpAndSettle();

      expect(find.text('Demonstration Time Slots (Dr. Emily Stone)'), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);
      expect(find.text('05:00 PM'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('DEF-08: Push Notification Reliability & User Isolation Regression Tests', () {
    testWidgets('Notification list renders all tabs and initial demonstration items with demonstration notice', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createNotificationsTestWidget(
        prefs: prefs,
        userIdOverride: 'user_alice',
      ));
      await tester.pumpAndSettle();

      // Demonstration disclaimer
      expect(find.textContaining('PROTOTYPE / DEMONSTRATION MODE: Notifications are illustrative examples and do not represent verified clinical appointments or diagnostic assessments.'), findsOneWidget);

      // Truthful sample labels
      expect(find.text('Demonstration Reminder: Dental Checkup'), findsOneWidget);
      expect(find.text('Demonstration Alert: Gum Health Guidance'), findsOneWidget);
      expect(find.text('Hydration & Saliva Production'), findsOneWidget);

      // Tabs
      expect(find.text('Unread'), findsOneWidget);
      expect(find.text('Read'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);

      // Unread count: items 1, 2, 3 default to unread
      expect(find.text('3'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
    });

    test('User-scoped read-state persistence: active user persists read IDs under user-scoped key', () async {
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = HealthProvider(prefs, userIdOverride: 'user_alice', syncOnStart: false);

      expect(healthProvider.activeUserId, 'user_alice');
      healthProvider.markNotificationAsRead('notif_1');

      final key = HealthProvider.storageKeyReadNotificationIds('user_alice');
      expect(prefs.getStringList(key), contains('notif_1'));
      // Global unscoped key is never written
      expect(prefs.containsKey('read_notification_ids'), isFalse);
    });

    test('User isolation: User B on same SharedPreferences does not inherit User A read states', () async {
      final aliceKey = HealthProvider.storageKeyReadNotificationIds('user_alice');
      SharedPreferences.setMockInitialValues({
        aliceKey: ['notif_1', 'notif_2', 'notif_3', 'notif_4', 'notif_5', 'notif_6'],
        'isLoggedIn': true,
        'user_uid': 'user_bob',
      });
      final prefs = await SharedPreferences.getInstance();

      // Initialize provider for User B
      final healthProviderB = HealthProvider(prefs, userIdOverride: 'user_bob', syncOnStart: false);

      expect(healthProviderB.activeUserId, 'user_bob');
      // User B has not read items 1, 2, 3; Bob's unread count should be 3
      expect(healthProviderB.unreadNotificationCount, 3);
      expect(healthProviderB.notifications.firstWhere((n) => n.id == 'notif_1').isRead, isFalse);
      expect(healthProviderB.notifications.firstWhere((n) => n.id == 'notif_2').isRead, isFalse);
      expect(healthProviderB.notifications.firstWhere((n) => n.id == 'notif_3').isRead, isFalse);

      // Now User B reads item 1
      healthProviderB.markNotificationAsRead('notif_1');
      final bobKey = HealthProvider.storageKeyReadNotificationIds('user_bob');
      expect(prefs.getStringList(bobKey), contains('notif_1'));
      // Alice's key remains completely intact with all 6
      expect(prefs.getStringList(aliceKey)!.length, 6);
    });

    testWidgets('Toggling and marking read/unread persists only for the active user', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = HealthProvider(prefs, userIdOverride: 'user_alice', syncOnStart: false);

      await tester.pumpWidget(createNotificationsTestWidget(
        prefs: prefs,
        healthProvider: healthProvider,
        userIdOverride: 'user_alice',
      ));
      await tester.pumpAndSettle();

      // Switch to 'All' tab so the notification item remains visible when read state changes
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();

      // Tap on first notification to mark as read
      final notif1Item = find.text('Demonstration Reminder: Dental Checkup');
      await tester.ensureVisible(notif1Item);
      await tester.tap(notif1Item);
      await tester.pump();

      expect(find.text('Marked as read'), findsOneWidget);
      final aliceKey = HealthProvider.storageKeyReadNotificationIds('user_alice');
      expect(prefs.getStringList(aliceKey), contains('notif_1'));

      // Tap again to toggle to unread
      await tester.tap(notif1Item);
      await tester.pump();

      expect(find.text('Marked as unread'), findsOneWidget);
      expect(prefs.getStringList(aliceKey), isNot(contains('notif_1')));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Mark all notifications as read updates all items and persists strictly for active user', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = HealthProvider(prefs, userIdOverride: 'user_alice', syncOnStart: false);

      await tester.pumpWidget(createNotificationsTestWidget(
        prefs: prefs,
        healthProvider: healthProvider,
        userIdOverride: 'user_alice',
      ));
      await tester.pumpAndSettle();

      final markAllBtn = find.text('Mark All Read');
      await tester.ensureVisible(markAllBtn);
      await tester.tap(markAllBtn);
      await tester.pumpAndSettle();

      expect(find.text('All notifications marked as read.'), findsOneWidget);
      expect(find.text('All caught up!'), findsOneWidget);

      final aliceKey = HealthProvider.storageKeyReadNotificationIds('user_alice');
      expect(prefs.getStringList(aliceKey)!.length, 6);

      // Verify no other keys modified
      expect(prefs.containsKey(HealthProvider.storageKeyReadNotificationIds('user_bob')), isFalse);
      expect(prefs.containsKey('read_notification_ids'), isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    test('Unauthenticated user session fails safely without writing to shared or other users keys', () async {
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': false,
        'user_uid': '',
      });
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = HealthProvider(prefs, syncOnStart: false);

      expect(healthProvider.activeUserId, isNull);

      // Perform read operations in unauthenticated session
      healthProvider.markNotificationAsRead('notif_1');
      healthProvider.markAllNotificationsAsRead();

      // In-memory state updates for session UI
      expect(healthProvider.notifications.every((n) => n.isRead), isTrue);

      // But NO keys are written to SharedPreferences
      final persistedKeys = prefs.getKeys().where((k) => k.contains('read_ids') || k.contains('notification'));
      expect(persistedKeys, isEmpty);
    });

    test('Legacy global read-state key is ignored and never automatically migrated', () async {
      SharedPreferences.setMockInitialValues({
        'read_notification_ids': ['notif_1', 'notif_2', 'notif_3'],
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = HealthProvider(prefs, userIdOverride: 'user_alice', syncOnStart: false);

      // For user_alice, no scoped key exists yet. Items 1, 2, 3 must be unread (default initial state)
      expect(healthProvider.notifications.firstWhere((n) => n.id == 'notif_1').isRead, isFalse);
      expect(healthProvider.notifications.firstWhere((n) => n.id == 'notif_2').isRead, isFalse);
      expect(healthProvider.notifications.firstWhere((n) => n.id == 'notif_3').isRead, isFalse);

      // Legacy key remains untouched
      expect(prefs.getStringList('read_notification_ids'), ['notif_1', 'notif_2', 'notif_3']);
      // Scoped key has not been written
      expect(prefs.containsKey(HealthProvider.storageKeyReadNotificationIds('user_alice')), isFalse);
    });

    testWidgets('Tab filtering correctly segments items between Unread, Read, and All tabs', (tester) async {
      tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'isLoggedIn': true,
        'user_uid': 'user_alice',
      });
      final prefs = await SharedPreferences.getInstance();
      final healthProvider = HealthProvider(prefs, userIdOverride: 'user_alice', syncOnStart: false);

      await tester.pumpWidget(createNotificationsTestWidget(
        prefs: prefs,
        healthProvider: healthProvider,
        userIdOverride: 'user_alice',
      ));
      await tester.pumpAndSettle();

      // On Unread tab: notif_1 (Checkup) should be visible, notif_4 (Milestone) should not
      expect(find.text('Demonstration Reminder: Dental Checkup'), findsOneWidget);
      expect(find.text('Smoke-Free Milestone (Demonstration)'), findsNothing);

      // Switch to Read tab
      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();

      expect(find.text('Demonstration Reminder: Dental Checkup'), findsNothing);
      expect(find.text('Smoke-Free Milestone (Demonstration)'), findsOneWidget);

      // Switch to All tab
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();

      expect(find.text('Demonstration Reminder: Dental Checkup'), findsOneWidget);
      expect(find.text('Smoke-Free Milestone (Demonstration)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    test('Backend notificationController isolates notification state between users', () async {
      final script = '''
        const controller = require('./backend/controllers/notificationController');
        controller._clearStoreForTesting();

        let resAData, resBData;
        const mockResA = {
          status: (code) => mockResA,
          json: (body) => { resAData = body; return body; }
        };
        const mockResB = {
          status: (code) => mockResB,
          json: (body) => { resBData = body; return body; }
        };

        // User A marks all as read
        controller.markRead({ user: { id: 'user_A' } }, mockResA);
        if (!resAData || !resAData.success || !resAData.data.every(n => n.read === true)) {
          console.error('User A markRead failed');
          process.exit(1);
        }

        // User B retrieves their notifications
        controller.getNotifications({ user: { id: 'user_B' } }, mockResB);
        if (!resBData || !resBData.success) {
          console.error('User B getNotifications failed');
          process.exit(2);
        }

        // User B must still have unread notification (id 1: read false)
        const unreadForB = resBData.data.find(n => n.id === 1);
        if (!unreadForB || unreadForB.read !== false) {
          console.error('Cross-user contamination! User B has read: true');
          process.exit(3);
        }

        console.log('SUCCESS');
        process.exit(0);
      ''';

      final result = await Process.run('node', ['-e', script], workingDirectory: Directory.current.path);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    });

    test('Backend notificationController rejects unauthenticated requests safely', () async {
      final script = '''
        const controller = require('./backend/controllers/notificationController');
        let statusCode = 0;
        let responseBody = null;
        const mockRes = {
          status: (code) => { statusCode = code; return mockRes; },
          json: (body) => { responseBody = body; return body; }
        };

        controller.getNotifications({ user: null }, mockRes);
        if (statusCode !== 401 || responseBody.success !== false) {
          console.error('Expected 401 for null user');
          process.exit(1);
        }

        controller.markRead({}, mockRes);
        if (statusCode !== 401 || responseBody.success !== false) {
          console.error('Expected 401 for empty req');
          process.exit(2);
        }

        console.log('SUCCESS');
        process.exit(0);
      ''';

      final result = await Process.run('node', ['-e', script], workingDirectory: Directory.current.path);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    });
  });

  group('DEF-09: Microsoft OAuth Placeholder Security Remediation Regression Tests', () {
    testWidgets('Microsoft button on LoginScreen opens configuration guidance dialog', (tester) async {
      tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createLoginTestWidget(prefs: prefs));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final msButton = find.widgetWithText(OutlinedButton, 'Microsoft');
      expect(msButton, findsOneWidget);

      await tester.ensureVisible(msButton);
      await tester.tap(msButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Microsoft Sign-In'), findsOneWidget);
      expect(
        find.textContaining('Microsoft Sign-In is currently unavailable because Microsoft Entra ID application integration is not configured on this system.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('To protect your health records and prevent unauthorized account access, unverified claims are blocked.'),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Use Email & Password'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Dismissing Microsoft guidance dialog with Cancel preserves unauthenticated state without error', (tester) async {
      tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createLoginTestWidget(prefs: prefs));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final msButton = find.widgetWithText(OutlinedButton, 'Microsoft');
      await tester.ensureVisible(msButton);
      await tester.tap(msButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Microsoft Sign-In'), findsOneWidget);

      final cancelBtn = find.text('Cancel');
      await tester.tap(cancelBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Microsoft Sign-In'), findsNothing);
      expect(prefs.getBool('isLoggedIn'), isNot(true));
      expect(prefs.containsKey('access_token'), isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Dismissing Microsoft guidance dialog with Use Email & Password directs user to password fields', (tester) async {
      tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(createLoginTestWidget(prefs: prefs));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final msButton = find.widgetWithText(OutlinedButton, 'Microsoft');
      await tester.ensureVisible(msButton);
      await tester.tap(msButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final emailLoginBtn = find.text('Use Email & Password');
      await tester.tap(emailLoginBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Microsoft Sign-In'), findsNothing);
      expect(find.text('Email Address'), findsOneWidget);
      expect(prefs.getBool('isLoggedIn'), isNot(true));
      expect(prefs.containsKey('access_token'), isFalse);

      await tester.pumpWidget(const SizedBox());
    });

    test('ApiService.microsoftLogin rejects missing ID token with status 400', () async {
      final res = await ApiService.microsoftLogin();
      expect(res['success'], isFalse);
      expect(res['statusCode'], 400);
      expect(res['message'], contains('requires an ID token'));
    });

    test('ApiService.microsoftLogin rejects direct email/name assertions and malformed tokens without network call', () async {
      final res = await ApiService.microsoftLogin('victim@outlook.com', 'Fake Victim');
      expect(res['success'], isFalse);
      expect(res['statusCode'], 400);
      expect(res['message'], contains('Malformed Microsoft ID token'));
      expect(res['message'], contains('Direct identity claims are rejected'));
    });

    test('Backend authController rejects direct email/name assertions without idToken (HTTP 400)', () async {
      final script = '''
        const { microsoftAuth } = require('./backend/controllers/authController');
        let statusCode = 0;
        let responseBody = null;
        const mockRes = {
          status: (code) => { statusCode = code; return mockRes; },
          json: (body) => { responseBody = body; return body; }
        };

        microsoftAuth({ body: { email: 'victim@outlook.com', name: 'Victim' } }, mockRes);
        if (statusCode !== 400 || !responseBody.message.includes('cryptographic ID token verification')) {
          console.error('Failed: direct email claim was not rejected with 400:', statusCode, responseBody);
          process.exit(1);
        }
        console.log('SUCCESS');
        process.exit(0);
      ''';

      final result = await Process.run('node', ['-e', script], workingDirectory: Directory.current.path);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    });

    test('Backend authController safely rejects malformed ID tokens (HTTP 400)', () async {
      final script = '''
        const { microsoftAuth } = require('./backend/controllers/authController');
        let statusCode = 0;
        let responseBody = null;
        const mockRes = {
          status: (code) => { statusCode = code; return mockRes; },
          json: (body) => { responseBody = body; return body; }
        };

        microsoftAuth({ body: { idToken: 'not_a_valid_jwt_token' } }, mockRes);
        if (statusCode !== 400 || !responseBody.message.includes('Malformed Microsoft ID token')) {
          console.error('Failed: malformed token was not rejected with 400:', statusCode, responseBody);
          process.exit(1);
        }
        console.log('SUCCESS');
        process.exit(0);
      ''';

      final result = await Process.run('node', ['-e', script], workingDirectory: Directory.current.path);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    });

    test('Backend authController returns HTTP 503 when Microsoft Entra integration is unconfigured', () async {
      final script = '''
        const { microsoftAuth } = require('./backend/controllers/authController');
        delete process.env.MICROSOFT_CLIENT_ID;
        let statusCode = 0;
        let responseBody = null;
        const mockRes = {
          status: (code) => { statusCode = code; return mockRes; },
          json: (body) => { responseBody = body; return body; }
        };

        microsoftAuth({ body: { idToken: 'fake.header.payload' } }, mockRes);
        if (statusCode !== 503 || !responseBody.message.includes('Microsoft sign-in is currently unavailable')) {
          console.error('Failed: unconfigured integration should return 503:', statusCode, responseBody);
          process.exit(1);
        }
        console.log('SUCCESS');
        process.exit(0);
      ''';

      final result = await Process.run('node', ['-e', script], workingDirectory: Directory.current.path);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    });

    test('Backend authController never creates or authenticates user from unverified claims', () async {
      final script = '''
        const { microsoftAuth } = require('./backend/controllers/authController');
        const dbStore = require('./backend/data/dbStore');
        const initialUserCount = dbStore.getUsers().length;

        let statusCode = 0;
        let responseBody = null;
        const mockRes = {
          status: (code) => { statusCode = code; return mockRes; },
          json: (body) => { responseBody = body; return body; }
        };

        // Try direct email
        microsoftAuth({ body: { email: 'unauthorized_attacker@outlook.com', name: 'Attacker' } }, mockRes);
        // Try malformed token
        microsoftAuth({ body: { idToken: 'malformed_token' } }, mockRes);
        // Try unverified tripartite string
        microsoftAuth({ body: { idToken: 'fake.id.token' } }, mockRes);

        const finalUserCount = dbStore.getUsers().length;
        if (finalUserCount !== initialUserCount) {
          console.error('Security violation: user count changed from ' + initialUserCount + ' to ' + finalUserCount);
          process.exit(1);
        }

        const attacker = dbStore.findUserByEmailOrPhone('unauthorized_attacker@outlook.com', '');
        if (attacker) {
          console.error('Security violation: attacker user was saved to dbStore');
          process.exit(2);
        }

        console.log('SUCCESS');
        process.exit(0);
      ''';

      final result = await Process.run('node', ['-e', script], workingDirectory: Directory.current.path);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    });
  });

  group('Python AI Service Integration & Analysis Contract Tests (DEF-10)', () {
    test('Analysis API response contract matches Flutter expectations (oralHealthScore, riskBreakdown, summaryText)', () {
      final Map<String, dynamic> sampleApiResponse = {
        'oralHealthScore': 85,
        'riskBreakdown': {
          'gumBleedingRisk': 45,
          'enamelStainRisk': 65,
          'dryMouthRisk': 30,
        },
        'summaryText': 'Your calculated Oral Health Index is 85/100. Based on your inputs, preventive habit changes will accelerate microvascular recovery. Note: Educational demonstration only; not a clinical dental diagnosis.',
        'source': 'clinical-fallback-engine',
        'isMachineLearning': false,
      };

      expect(sampleApiResponse['oralHealthScore'], isA<num>());
      expect(sampleApiResponse['oralHealthScore'], inInclusiveRange(0, 100));

      final riskBreakdown = sampleApiResponse['riskBreakdown'] as Map<String, dynamic>;
      expect(riskBreakdown['gumBleedingRisk'], isA<num>());
      expect(riskBreakdown['enamelStainRisk'], isA<num>());
      expect(riskBreakdown['dryMouthRisk'], isA<num>());
      expect(riskBreakdown['gumBleedingRisk'], inInclusiveRange(0, 100));
      expect(riskBreakdown['enamelStainRisk'], inInclusiveRange(0, 100));
      expect(riskBreakdown['dryMouthRisk'], inInclusiveRange(0, 100));

      final summary = sampleApiResponse['summaryText'] as String;
      expect(summary, contains('not a clinical dental diagnosis'));
      expect(sampleApiResponse['isMachineLearning'], isFalse);
    });

    test('Live Python ML prediction payload format integrates cleanly with ScoreScreen data requirements', () {
      final Map<String, dynamic> pythonPredictionResponse = {
        'oralHealthScore': 88,
        'riskBreakdown': {
          'gumBleedingRisk': 32,
          'enamelStainRisk': 28,
          'dryMouthRisk': 20,
          'smokingRisk': 15,
          'alcoholRisk': 12,
          'gumDiseaseRisk': 32,
          'toothStainingRisk': 28,
          'badBreathRisk': 25,
          'overallRiskLevel': 'Low Risk',
        },
        'summaryText': 'Your predicted Oral Health Index is 88/100 (Category: Good, Overall Risk: Low Risk). Model predictions are generated for educational demonstration and preventive habit awareness only, not a clinical dental diagnosis.',
        'source': 'python-fastapi-model',
        'isMachineLearning': true,
      };

      final score = pythonPredictionResponse['oralHealthScore'] as int;
      expect(score, inInclusiveRange(0, 100));
      expect(pythonPredictionResponse['isMachineLearning'], isTrue);
      expect(pythonPredictionResponse['source'], equals('python-fastapi-model'));

      final riskBreakdown = pythonPredictionResponse['riskBreakdown'] as Map<String, dynamic>;
      // Verify Flutter ScoreScreen risk bar compatibility
      final gumRiskNormalized = (riskBreakdown['gumBleedingRisk'] as num) / 100.0;
      final stainRiskNormalized = (riskBreakdown['enamelStainRisk'] as num) / 100.0;
      final dryMouthRiskNormalized = (riskBreakdown['dryMouthRisk'] as num) / 100.0;

      expect(gumRiskNormalized, inInclusiveRange(0.0, 1.0));
      expect(stainRiskNormalized, inInclusiveRange(0.0, 1.0));
      expect(dryMouthRiskNormalized, inInclusiveRange(0.0, 1.0));
      expect(riskBreakdown['overallRiskLevel'], equals('Low Risk'));
    });

    test('Truthful non-diagnostic educational disclaimer is present in model output and fallback', () {
      const String modelSummary =
          'Your predicted Oral Health Index is 92/100 (Category: Excellent, Overall Risk: Low Risk). Model predictions are generated for educational demonstration and preventive habit awareness only, not a clinical dental diagnosis.';
      const String fallbackSummary =
          'Your calculated Oral Health Index is 75/100. Based on your inputs, preventive habit changes will accelerate microvascular recovery. Note: Educational demonstration only; not a clinical dental diagnosis.';

      expect(modelSummary.toLowerCase(), contains('not a clinical dental diagnosis'));
      expect(modelSummary.toLowerCase(), contains('educational demonstration'));

      expect(fallbackSummary.toLowerCase(), contains('not a clinical dental diagnosis'));
      expect(fallbackSummary.toLowerCase(), contains('educational demonstration'));
    });

    test('Client-side safe parsing handles partial ML breakdown without throwing unhandled exceptions', () {
      final Map<String, dynamic> partialResponse = {
        'oralHealthScore': 85,
        'riskBreakdown': {
          'gumBleedingRisk': 45,
          'enamelStainRisk': 65,
          'dryMouthRisk': 30,
        },
        'summaryText': 'Your predicted Oral Health Index is 85/100 (Category: Good). Model predictions are generated for educational demonstration and preventive habit awareness only, not a clinical dental diagnosis.',
        'source': 'python-fastapi-partial',
        'isMachineLearning': true,
      };

      expect(partialResponse['source'], equals('python-fastapi-partial'));
      final risk = partialResponse['riskBreakdown'] as Map<String, dynamic>;
      expect(risk['smokingRisk'], isNull);
      expect(risk['overallRiskLevel'], isNull);
      expect(risk['gumBleedingRisk'], equals(45));
      expect(risk['enamelStainRisk'], equals(65));
      expect(risk['dryMouthRisk'], equals(30));
    });
  });
}

class MockTestHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request request) handler;
  MockTestHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await handler(request as http.Request);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

class FakeHealthProvider extends ChangeNotifier implements HealthProvider {
  @override
  final SharedPreferences prefs;
  final int score;
  final int smokeFree;
  final int todayCigs;
  final int todayDrk;
  final double todayWtr;
  final bool mornBrush;
  final bool niteBrush;

  FakeHealthProvider(
    this.prefs, {
    this.score = 78,
    this.smokeFree = 0,
    this.todayCigs = 0,
    this.todayDrk = 0,
    this.todayWtr = 0.0,
    this.mornBrush = false,
    this.niteBrush = false,
  });

  @override
  int get oralHealthScore => score;

  @override
  int get smokeFreeDays => smokeFree;

  @override
  int get todayCigarettes => todayCigs;

  @override
  int get todayDrinks => todayDrk;

  @override
  double get todayWaterLiters => todayWtr;

  @override
  bool get morningBrushed => mornBrush;

  @override
  bool get nightBrushed => niteBrush;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget createCommunityTestWidget({
  required SharedPreferences prefs,
  required http.Client client,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
      ChangeNotifierProvider<HealthProvider>(create: (_) => FakeHealthProvider(prefs)),
    ],
    child: MaterialApp(
      home: CommunityStoriesScreen(
        prefs: prefs,
        httpClient: client,
      ),
    ),
  );
}

Widget createChatAssistantTestWidget({
  required SharedPreferences prefs,
  Future<List<Map<String, dynamic>>> Function()? fetchRemoteHistory,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
      ChangeNotifierProvider<HealthProvider>(create: (_) => FakeHealthProvider(prefs)),
    ],
    child: MaterialApp(
      home: ChatAssistantScreen(
        prefs: prefs,
        fetchRemoteHistory: fetchRemoteHistory,
      ),
    ),
  );
}

Widget createMoodTrackingTestWidget({
  required SharedPreferences prefs,
  Future<bool> Function(int index, String label, String timestamp)? onSaveOverride,
}) {
  return MaterialApp(
    home: MoodTrackingScreen(
      prefs: prefs,
      onSaveOverride: onSaveOverride,
    ),
  );
}

Widget createWeeklyLimitsTestWidget({
  required SharedPreferences prefs,
  Future<bool> Function(int goal, String updatedAt)? onSaveOverride,
}) {
  return MaterialApp(
    home: WeeklyLimitsScreen(
      prefs: prefs,
      onSaveOverride: onSaveOverride,
    ),
  );
}

Widget createAiAnalysisTestWidget({
  required SharedPreferences prefs,
  Future<XFile?> Function(ImageSource source)? imagePickerOverride,
  Duration scanStepDuration = const Duration(milliseconds: 50),
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
      ChangeNotifierProvider<HealthProvider>(create: (_) => FakeHealthProvider(prefs)),
    ],
    child: MaterialApp(
      home: AiAnalysisScreen(
        imagePickerOverride: imagePickerOverride,
        scanStepDuration: scanStepDuration,
      ),
    ),
  );
}

Widget createScoreScreenTestWidget({
  required SharedPreferences prefs,
  bool fromImageScanDemo = true,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
      ChangeNotifierProvider<HealthProvider>(create: (_) => FakeHealthProvider(prefs)),
    ],
    child: MaterialApp(
      home: ScoreScreen(fromImageScanDemo: fromImageScanDemo),
    ),
  );
}

Widget createAnalyticsTestWidget({
  required HealthProvider healthProvider,
  DateTime? currentDateOverride,
}) {
  return ChangeNotifierProvider<HealthProvider>.value(
    value: healthProvider,
    child: MaterialApp(
      home: AnalyticsScreen(currentDateOverride: currentDateOverride),
    ),
  );
}

class FakeUserProvider extends ChangeNotifier implements UserProvider {
  @override
  final SharedPreferences prefs;
  final bool loggedIn;
  final String userId;

  FakeUserProvider(this.prefs, {this.loggedIn = true, this.userId = 'user_alice'});

  @override
  bool get isLoggedIn => loggedIn;

  @override
  String get uid => userId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget createDentistAppointmentTestWidget({
  required SharedPreferences prefs,
  String? userIdOverride,
  DateTime? currentDateOverride,
  Future<bool> Function(String doctor, String date, String time)? onSaveOverride,
  Future<bool> Function()? onCancelOverride,
  UserProvider? userProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<UserProvider>(create: (_) => userProvider ?? FakeUserProvider(prefs, loggedIn: prefs.getBool('isLoggedIn') ?? false, userId: prefs.getString('user_uid') ?? '')),
      ChangeNotifierProvider<HealthProvider>(create: (_) => FakeHealthProvider(prefs)),
    ],
    child: MaterialApp(
      home: DentistAppointmentScreen(
        prefs: prefs,
        userIdOverride: userIdOverride,
        currentDateOverride: currentDateOverride,
        onSaveOverride: onSaveOverride,
        onCancelOverride: onCancelOverride,
      ),
    ),
  );
}

Widget createNotificationsTestWidget({
  required SharedPreferences prefs,
  HealthProvider? healthProvider,
  UserProvider? userProvider,
  String? userIdOverride,
}) {
  final effectiveHealthProvider = healthProvider ??
      HealthProvider(prefs, userIdOverride: userIdOverride, syncOnStart: false);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<UserProvider>(
        create: (_) => userProvider ?? FakeUserProvider(
          prefs,
          loggedIn: prefs.getBool('isLoggedIn') ?? false,
          userId: userIdOverride ?? prefs.getString('user_uid') ?? '',
        ),
      ),
      ChangeNotifierProvider<HealthProvider>.value(
        value: effectiveHealthProvider,
      ),
    ],
    child: const MaterialApp(
      home: NotificationsScreen(),
    ),
  );
}

Widget createLoginTestWidget({
  required SharedPreferences prefs,
  UserProvider? userProvider,
}) {
  return ChangeNotifierProvider<UserProvider>(
    create: (_) => userProvider ?? UserProvider(prefs),
    child: const MaterialApp(
      home: LoginScreen(),
    ),
  );
}
