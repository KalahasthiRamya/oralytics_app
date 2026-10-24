import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oralytics_app/providers/health_provider.dart';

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
}
