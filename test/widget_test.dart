// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oralytics_app/main.dart';
import 'package:oralytics_app/providers/user_provider.dart';
import 'package:oralytics_app/providers/health_provider.dart';
import 'package:oralytics_app/providers/theme_provider.dart';

void main() {
  testWidgets('OralyticsApp smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => UserProvider(prefs)),
          ChangeNotifierProvider(create: (_) => HealthProvider(prefs)),
          ChangeNotifierProvider(create: (_) => ThemeProvider(prefs)),
        ],
        child: const OralyticsApp(),
      ),
    );

    expect(find.byType(OralyticsApp), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
