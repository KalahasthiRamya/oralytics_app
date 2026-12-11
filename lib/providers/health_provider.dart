import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/firebase_service.dart';

class AppNotificationItem {
  final String id;
  final String title;
  final String desc;
  final IconData icon;
  final String category;
  final DateTime timestamp;
  bool isRead;

  AppNotificationItem({
    required this.id,
    required this.title,
    required this.desc,
    required this.icon,
    required this.category,
    required this.timestamp,
    this.isRead = false,
  });
}

class HealthProvider with ChangeNotifier {
  final SharedPreferences prefs;
  final String? userIdOverride;
  final bool _syncOnStart;

  String? _sessionUserId;
  bool _hasInitializedSession = false;

  // Streaks
  int _smokeFreeDays = 0;
  int _alcoholFreeDays = 0;
  int _hydrationStreak = 0;

  // Daily Tracking State
  int _todayCigarettes = 0;
  int _todayDrinks = 0;
  double _todayWaterLiters = 0.0;
  bool _morningBrushed = false;
  bool _nightBrushed = false;
  bool _isLoadingDailySummary = false;

  // Health Score & AI/ML State
  int _oralHealthScore = 78;
  Map<String, dynamic>? _riskBreakdown;
  String? _aiSummaryText;
  String? _aiSource;
  bool _isMachineLearning = false;
  List<Map<String, dynamic>> _aiDailyGoals = [];
  List<String> _aiInsights = [];

  // Backend Recovery & Weekly Report State
  Map<String, dynamic>? _smokingRecovery;
  Map<String, dynamic>? _alcoholRecovery;
  Map<String, dynamic>? _weeklyReport;

  // Notifications
  List<AppNotificationItem> _notifications = [];

  static String storageKeyReadNotificationIds(String uid) =>
      'oralytics_notifications_${uid}_read_ids';

  static String storageKeyHealthMetric(String uid, String metric) =>
      'oralytics_health_${uid}_$metric';

  String? get activeUserId {
    if (userIdOverride != null) {
      final overrideId = userIdOverride!.trim();
      return overrideId.isNotEmpty ? overrideId : null;
    }
    if (_sessionUserId != null && _sessionUserId!.trim().isNotEmpty) {
      return _sessionUserId!.trim();
    }
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final uid = prefs.getString('user_uid');
    if (isLoggedIn && uid != null && uid.trim().isNotEmpty) {
      return uid.trim();
    }
    return null;
  }

  HealthProvider(this.prefs, {this.userIdOverride, bool syncOnStart = true})
      : _syncOnStart = syncOnStart {
    _sessionUserId = activeUserId;
    _hasInitializedSession = true;
    _loadStateForCurrentUser();
    _initNotifications();
    if (_syncOnStart && activeUserId != null) {
      syncAllAuthenticatedData();
    }
  }

  void _loadStateForCurrentUser() {
    final uid = activeUserId;
    if (uid != null) {
      _smokeFreeDays = prefs.getInt(storageKeyHealthMetric(uid, 'smokeFreeDays')) ?? 0;
      _alcoholFreeDays = prefs.getInt(storageKeyHealthMetric(uid, 'alcoholFreeDays')) ?? 0;
      _hydrationStreak = prefs.getInt(storageKeyHealthMetric(uid, 'hydrationStreak')) ?? 0;
      _oralHealthScore = prefs.getInt(storageKeyHealthMetric(uid, 'oralHealthScore')) ?? 78;

      _todayCigarettes = prefs.getInt(storageKeyHealthMetric(uid, 'todayCigarettes')) ?? 0;
      _todayDrinks = prefs.getInt(storageKeyHealthMetric(uid, 'todayDrinks')) ?? 0;
      _todayWaterLiters = prefs.getDouble(storageKeyHealthMetric(uid, 'todayWaterLiters')) ?? 0.0;
      _morningBrushed = prefs.getBool(storageKeyHealthMetric(uid, 'morningBrushed')) ?? false;
      _nightBrushed = prefs.getBool(storageKeyHealthMetric(uid, 'nightBrushed')) ?? false;

      _aiSummaryText = prefs.getString(storageKeyHealthMetric(uid, 'aiSummaryText'));
      _aiSource = prefs.getString(storageKeyHealthMetric(uid, 'aiSource'));
      _isMachineLearning = prefs.getBool(storageKeyHealthMetric(uid, 'isMachineLearning')) ?? false;

      final rawRisk = prefs.getString(storageKeyHealthMetric(uid, 'riskBreakdown'));
      if (rawRisk != null && rawRisk.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawRisk);
          _riskBreakdown = decoded is Map ? Map<String, dynamic>.from(decoded) : null;
        } catch (_) {
          _riskBreakdown = null;
        }
      } else {
        _riskBreakdown = null;
      }
    } else if (!(prefs.getBool('isLoggedIn') ?? false)) {
      // Unauthenticated initialization fallback for unit tests / pre-login state
      _smokeFreeDays = prefs.getInt('smokeFreeDays') ?? 5;
      _alcoholFreeDays = prefs.getInt('alcoholFreeDays') ?? 3;
      _hydrationStreak = prefs.getInt('hydrationStreak') ?? 7;
      _oralHealthScore = prefs.getInt('oralHealthScore') ?? 78;

      _todayCigarettes = prefs.getInt('todayCigarettes') ?? 0;
      _todayDrinks = prefs.getInt('todayDrinks') ?? 0;
      _todayWaterLiters = prefs.getDouble('todayWaterLiters') ?? 0.0;
      _morningBrushed = prefs.getBool('morningBrushed') ?? false;
      _nightBrushed = prefs.getBool('nightBrushed') ?? false;
      _riskBreakdown = null;
      _aiSummaryText = null;
      _aiSource = null;
      _isMachineLearning = false;
    } else {
      _resetInMemoryState();
    }
  }

  void _resetInMemoryState() {
    _smokeFreeDays = 0;
    _alcoholFreeDays = 0;
    _hydrationStreak = 0;
    _todayCigarettes = 0;
    _todayDrinks = 0;
    _todayWaterLiters = 0.0;
    _morningBrushed = false;
    _nightBrushed = false;
    _oralHealthScore = 78;
    _riskBreakdown = null;
    _aiSummaryText = null;
    _aiSource = null;
    _isMachineLearning = false;
    _aiDailyGoals = [];
    _aiInsights = [];
    _smokingRecovery = null;
    _alcoholRecovery = null;
    _weeklyReport = null;
  }

  void _purgeLegacyUnscopedKeys() {
    const legacyKeys = [
      'smokeFreeDays',
      'alcoholFreeDays',
      'hydrationStreak',
      'oralHealthScore',
      'todayCigarettes',
      'todayDrinks',
      'todayWaterLiters',
      'morningBrushed',
      'nightBrushed',
    ];
    for (final key in legacyKeys) {
      prefs.remove(key);
    }
  }

  void _initNotifications() {
    final uid = activeUserId;
    List<String>? readIds;
    if (uid != null) {
      readIds = prefs.getStringList(storageKeyReadNotificationIds(uid));
    }

    _notifications = [
      AppNotificationItem(
        id: 'notif_1',
        title: 'Demonstration Reminder: Dental Checkup',
        desc: 'Educational reminder: Routine dental checkups and professional cleanings are recommended every 6 months.',
        icon: Icons.medical_services_rounded,
        category: 'Sample Reminder',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        isRead: readIds != null ? readIds.contains('notif_1') : false,
      ),
      AppNotificationItem(
        id: 'notif_2',
        title: 'Demonstration Alert: Gum Health Guidance',
        desc: 'Sample alert: If you experience bleeding or tender gums, schedule an evaluation with a licensed dental clinic.',
        icon: Icons.warning_amber_rounded,
        category: 'Sample Alert',
        timestamp: DateTime.now().subtract(const Duration(hours: 5)),
        isRead: readIds != null ? readIds.contains('notif_2') : false,
      ),
      AppNotificationItem(
        id: 'notif_3',
        title: 'Hydration & Saliva Production',
        desc: 'Logging your daily water intake helps maintain natural saliva flow and prevents dry mouth.',
        icon: Icons.water_drop_rounded,
        category: 'Tip',
        timestamp: DateTime.now().subtract(const Duration(hours: 12)),
        isRead: readIds != null ? readIds.contains('notif_3') : false,
      ),
      AppNotificationItem(
        id: 'notif_4',
        title: 'Smoke-Free Milestone (Demonstration)',
        desc: 'Demonstration sample: Celebrating consecutive smoke-free milestones helps motivate oral tissue recovery.',
        icon: Icons.local_fire_department_rounded,
        category: 'Milestone',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        isRead: readIds != null ? readIds.contains('notif_4') : true,
      ),
      AppNotificationItem(
        id: 'notif_5',
        title: 'Alcohol-Free Progress (Demonstration)',
        desc: 'Demonstration sample: Tracking alcohol-free days supports oral microbiome balance and tissue regeneration.',
        icon: Icons.wine_bar_rounded,
        category: 'Milestone',
        timestamp: DateTime.now().subtract(const Duration(days: 2)),
        isRead: readIds != null ? readIds.contains('notif_5') : true,
      ),
      AppNotificationItem(
        id: 'notif_6',
        title: 'Whitening Goal Tip',
        desc: 'Rinse your mouth with water after consuming coffee or dark teas to protect enamel from stains.',
        icon: Icons.tips_and_updates_rounded,
        category: 'Tip',
        timestamp: DateTime.now().subtract(const Duration(days: 3)),
        isRead: readIds != null ? readIds.contains('notif_6') : true,
      ),
    ];
  }

  List<AppNotificationItem> get notifications => _notifications;
  List<AppNotificationItem> get unreadNotifications => _notifications.where((n) => !n.isRead).toList();
  List<AppNotificationItem> get readNotifications => _notifications.where((n) => n.isRead).toList();
  int get unreadNotificationCount => unreadNotifications.length;

  void _syncBackendNotificationRead(String id) {
    if (_syncOnStart && activeUserId != null && id.startsWith('backend_')) {
      final rawId = id.substring('backend_'.length).trim();
      if (rawId.isNotEmpty) {
        ApiService.markNotificationsRead(ids: [rawId]);
      }
    }
  }

  void markNotificationAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index].isRead = true;
      _saveReadNotifications();
      _syncBackendNotificationRead(id);
      notifyListeners();
    }
  }

  void markNotificationAsUnread(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && _notifications[index].isRead) {
      _notifications[index].isRead = false;
      _saveReadNotifications();
      notifyListeners();
    }
  }

  void toggleNotificationReadStatus(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      final nextRead = !_notifications[index].isRead;
      _notifications[index].isRead = nextRead;
      _saveReadNotifications();
      if (nextRead) {
        _syncBackendNotificationRead(id);
      }
      notifyListeners();
    }
  }

  void markAllNotificationsAsRead() {
    bool updated = false;
    for (var n in _notifications) {
      if (!n.isRead) {
        n.isRead = true;
        updated = true;
      }
    }
    if (updated) {
      _saveReadNotifications();
      if (_syncOnStart && activeUserId != null) {
        ApiService.markNotificationsRead();
      }
      notifyListeners();
    }
  }

  void _saveReadNotifications() {
    final uid = activeUserId;
    if (uid == null) {
      return;
    }
    final readIds = _notifications.where((n) => n.isRead).map((n) => n.id).toList();
    prefs.setStringList(storageKeyReadNotificationIds(uid), readIds);
  }

  void updateSessionUser({String? newUserId}) {
    final normalizedNew = (newUserId != null && newUserId.trim().isNotEmpty) ? newUserId.trim() : null;
    if (_hasInitializedSession && normalizedNew == _sessionUserId) {
      return;
    }
    _sessionUserId = normalizedNew;
    _resetInMemoryState();
    if (normalizedNew == null) {
      _purgeLegacyUnscopedKeys();
      _initNotifications();
      notifyListeners();
      return;
    }
    _loadStateForCurrentUser();
    _initNotifications();
    notifyListeners();
    if (_syncOnStart) {
      syncAllAuthenticatedData();
    }
  }

  void setNotificationsForTesting(List<AppNotificationItem> items) {
    _notifications = items;
    notifyListeners();
  }

  Future<void> syncAllAuthenticatedData() async {
    if (activeUserId == null) return;
    await Future.wait([
      _fetchHealth(),
      fetchDailySummary(),
      fetchAIAnalysis(),
      fetchAIRecommendations(),
      fetchRecoveryData(),
      fetchWeeklyReport(),
      fetchNotifications(),
    ]);
  }

  Future<void> _fetchHealth() async {
    try {
      final res = await ApiService.getProfile();
      if (res['data'] != null && res['data']['oralHealthScore'] != null) {
        _oralHealthScore = (res['data']['oralHealthScore'] as num).toInt();
        _saveData();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Health provider sync notice: $e");
    }
  }

  Future<void> fetchAIAnalysis() async {
    if (activeUserId == null) return;
    try {
      final res = await ApiService.getAIAnalysis();
      if (res['success'] == true && res['data'] is Map) {
        final data = Map<String, dynamic>.from(res['data'] as Map);
        if (data['oralHealthScore'] is num) {
          _oralHealthScore = (data['oralHealthScore'] as num).round().clamp(0, 100);
        }
        if (data['riskBreakdown'] is Map) {
          _riskBreakdown = Map<String, dynamic>.from(data['riskBreakdown'] as Map);
        }
        _aiSummaryText = data['summaryText']?.toString();
        _aiSource = data['source']?.toString();
        _isMachineLearning = data['isMachineLearning'] == true;
        _saveData();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("AI analysis sync notice: $e");
    }
  }

  Future<void> fetchAIRecommendations() async {
    if (activeUserId == null) return;
    try {
      final res = await ApiService.getAIRecommendations();
      if (res['success'] == true && res['data'] is Map) {
        final data = res['data'] as Map;
        if (data['dailyGoals'] is List) {
          _aiDailyGoals = (data['dailyGoals'] as List)
              .whereType<Map>()
              .map((g) => Map<String, dynamic>.from(g))
              .toList();
        }
        if (data['insights'] is List) {
          _aiInsights = (data['insights'] as List).map((e) => e.toString()).toList();
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint("AI recommendations sync notice: $e");
    }
  }

  Future<void> fetchRecoveryData() async {
    if (activeUserId == null) return;
    try {
      final results = await Future.wait([
        ApiService.getSmokingRecovery(),
        ApiService.getAlcoholRecovery(),
      ]);
      final smokeRes = results[0];
      final alcRes = results[1];
      if (smokeRes['success'] == true && smokeRes['data'] is Map) {
        _smokingRecovery = Map<String, dynamic>.from(smokeRes['data'] as Map);
        if (_smokingRecovery!['smokeFreeDays'] is num) {
          _smokeFreeDays = (_smokingRecovery!['smokeFreeDays'] as num).toInt();
        }
      }
      if (alcRes['success'] == true && alcRes['data'] is Map) {
        _alcoholRecovery = Map<String, dynamic>.from(alcRes['data'] as Map);
        if (_alcoholRecovery!['alcoholFreeDays'] is num) {
          _alcoholFreeDays = (_alcoholRecovery!['alcoholFreeDays'] as num).toInt();
        }
      }
      _saveData();
      notifyListeners();
    } catch (e) {
      debugPrint("Recovery sync notice: $e");
    }
  }

  Future<void> fetchWeeklyReport() async {
    if (activeUserId == null) return;
    try {
      final res = await ApiService.getWeeklyReport();
      if (res['success'] == true && res['data'] is Map) {
        _weeklyReport = Map<String, dynamic>.from(res['data'] as Map);
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Weekly report sync notice: $e");
    }
  }

  Future<void> fetchNotifications() async {
    final uid = activeUserId;
    if (uid == null) return;
    try {
      final res = await ApiService.getNotifications();
      if (res['success'] == true && res['data'] is List) {
        final localReadIds = prefs.getStringList(storageKeyReadNotificationIds(uid)) ?? <String>[];
        final remoteItems = (res['data'] as List).whereType<Map>().toList();
        if (remoteItems.isNotEmpty) {
          final merged = <AppNotificationItem>[];
          for (final raw in remoteItems) {
            final id = 'backend_${raw['id']}';
            final title = (raw['title'] ?? 'Reminder').toString();
            final body = (raw['body'] ?? '').toString();
            final isRead = localReadIds.contains(id) || (raw['read'] == true);
            merged.add(AppNotificationItem(
              id: id,
              title: title,
              desc: body,
              icon: title.toLowerCase().contains('water') || title.toLowerCase().contains('hydrat')
                  ? Icons.water_drop_rounded
                  : (title.toLowerCase().contains('achievement') || title.toLowerCase().contains('smoke')
                      ? Icons.local_fire_department_rounded
                      : Icons.notifications_active_rounded),
              category: 'Account',
              timestamp: DateTime.now(),
              isRead: isRead,
            ));
          }
          // Preserve educational tips/alerts not duplicated from backend
          for (final item in _notifications) {
            if (!merged.any((m) => m.title == item.title)) {
              merged.add(item);
            }
          }
          _notifications = merged;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint("Notifications sync notice: $e");
    }
  }

  void applyAssessmentResult(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is Map) {
      final aiReport = data['aiReport'];
      final assessment = data['assessment'];
      if (aiReport is Map) {
        if (aiReport['oralHealthScore'] is num) {
          _oralHealthScore = (aiReport['oralHealthScore'] as num).round().clamp(0, 100);
        }
        if (aiReport['riskBreakdown'] is Map) {
          _riskBreakdown = Map<String, dynamic>.from(aiReport['riskBreakdown'] as Map);
        }
        _aiSummaryText = aiReport['summaryText']?.toString();
        _aiSource = aiReport['source']?.toString();
        _isMachineLearning = aiReport['isMachineLearning'] == true;
      } else if (assessment is Map) {
        if (assessment['oralHealthScore'] is num) {
          _oralHealthScore = (assessment['oralHealthScore'] as num).round().clamp(0, 100);
        }
        if (assessment['riskBreakdown'] is Map) {
          _riskBreakdown = Map<String, dynamic>.from(assessment['riskBreakdown'] as Map);
        }
      }
      _saveData();
      notifyListeners();
    }
  }

  int get smokeFreeDays => _smokeFreeDays;
  int get alcoholFreeDays => _alcoholFreeDays;
  int get hydrationStreak => _hydrationStreak;
  int get oralHealthScore => _oralHealthScore;
  Map<String, dynamic>? get riskBreakdown => _riskBreakdown;
  String? get aiSummaryText => _aiSummaryText;
  String? get aiSource => _aiSource;
  bool get isMachineLearning => _isMachineLearning;
  List<Map<String, dynamic>> get aiDailyGoals => _aiDailyGoals;
  List<String> get aiInsights => _aiInsights;
  Map<String, dynamic>? get smokingRecovery => _smokingRecovery;
  Map<String, dynamic>? get alcoholRecovery => _alcoholRecovery;
  Map<String, dynamic>? get weeklyReport => _weeklyReport;

  double get moneySaved {
    final backendSaved = _smokingRecovery?['moneySaved'];
    if (backendSaved is num && backendSaved > 0) {
      return backendSaved.toDouble();
    }
    return (_smokeFreeDays * 120.0) + (_alcoholFreeDays * 150.0);
  }

  // Daily tracking getters
  int get todayCigarettes => _todayCigarettes;
  int get todayDrinks => _todayDrinks;
  double get todayWaterLiters => _todayWaterLiters;
  bool get morningBrushed => _morningBrushed;
  bool get nightBrushed => _nightBrushed;
  bool get isLoadingDailySummary => _isLoadingDailySummary;

  Future<void> fetchDailySummary() async {
    _isLoadingDailySummary = true;
    notifyListeners();
    try {
      final res = await ApiService.getDailySummary();
      if (res['success'] == true && res['data'] != null) {
        final data = res['data'];
        _todayCigarettes = (data['cigarettesLoggedToday'] as num?)?.toInt() ?? _todayCigarettes;
        _todayDrinks = (data['drinksLoggedToday'] as num?)?.toInt() ?? _todayDrinks;
        _todayWaterLiters = (data['waterIntakeLiters'] as num?)?.toDouble() ?? _todayWaterLiters;
        _morningBrushed = data['brushingAM'] ?? _morningBrushed;
        _nightBrushed = data['brushingPM'] ?? _nightBrushed;
        _saveDailyHabits();
      }
    } catch (e) {
      debugPrint("Daily summary sync error: $e");
    } finally {
      _isLoadingDailySummary = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> logSmokingHabit({int count = 1, String trigger = 'Stress'}) async {
    final res = await ApiService.logSmoking(count: count, trigger: trigger);
    if (res['success'] == true) {
      if (res['data']?['summary'] != null) {
        final summary = res['data']['summary'];
        _todayCigarettes = (summary['cigarettesLoggedToday'] as num?)?.toInt() ?? (_todayCigarettes + count);
      } else {
        _todayCigarettes += count;
      }
      _saveDailyHabits();
      notifyListeners();
    }
    return res;
  }

  Future<Map<String, dynamic>> logAlcoholHabit({int count = 1, String drinkType = 'Beer'}) async {
    final res = await ApiService.logAlcohol(count: count, drinkType: drinkType);
    if (res['success'] == true) {
      if (res['data']?['summary'] != null) {
        final summary = res['data']['summary'];
        _todayDrinks = (summary['drinksLoggedToday'] as num?)?.toInt() ?? (_todayDrinks + count);
      } else {
        _todayDrinks += count;
      }
      _saveDailyHabits();
      notifyListeners();
    }
    return res;
  }

  Future<Map<String, dynamic>> logWaterIntake({double liters = 0.25}) async {
    final res = await ApiService.logWater(liters: liters);
    if (res['success'] == true) {
      if (res['data']?['summary'] != null) {
        final summary = res['data']['summary'];
        _todayWaterLiters = (summary['waterIntakeLiters'] as num?)?.toDouble() ?? (_todayWaterLiters + liters);
      } else {
        _todayWaterLiters += liters;
      }
      _saveDailyHabits();
      notifyListeners();
    }
    return res;
  }

  Future<Map<String, dynamic>> logBrushingHabit({required bool morning, required bool night}) async {
    final res = await ApiService.logBrushing(morning: morning, night: night);
    if (res['success'] == true) {
      _morningBrushed = morning;
      _nightBrushed = night;
      _saveDailyHabits();
      notifyListeners();
    }
    return res;
  }

  void _saveDailyHabits() {
    final uid = activeUserId;
    if (uid != null) {
      prefs.setInt(storageKeyHealthMetric(uid, 'todayCigarettes'), _todayCigarettes);
      prefs.setInt(storageKeyHealthMetric(uid, 'todayDrinks'), _todayDrinks);
      prefs.setDouble(storageKeyHealthMetric(uid, 'todayWaterLiters'), _todayWaterLiters);
      prefs.setBool(storageKeyHealthMetric(uid, 'morningBrushed'), _morningBrushed);
      prefs.setBool(storageKeyHealthMetric(uid, 'nightBrushed'), _nightBrushed);
    }
  }

  void logSmokeFreeDay() {
    _smokeFreeDays++;
    _oralHealthScore += 1;
    if (_oralHealthScore > 100) _oralHealthScore = 100;
    _saveData();
    notifyListeners();
    ApiService.logHabit('smoke_free_day', {'smokeFreeDays': _smokeFreeDays, 'oralHealthScore': _oralHealthScore});
  }

  void logAlcoholFreeDay() {
    _alcoholFreeDays++;
    _oralHealthScore += 1;
    if (_oralHealthScore > 100) _oralHealthScore = 100;
    _saveData();
    notifyListeners();
    ApiService.logHabit('alcohol_free_day', {'alcoholFreeDays': _alcoholFreeDays, 'oralHealthScore': _oralHealthScore});
  }

  void logWater() {
    _hydrationStreak++;
    _saveData();
    notifyListeners();
    ApiService.logHabit('water', {'hydrationStreak': _hydrationStreak});
  }

  void updateScore(int newScore) {
    _oralHealthScore = newScore.clamp(0, 100);
    _saveData();
    notifyListeners();
  }

  void resetSmokeFreeStreak() {
    _smokeFreeDays = 0;
    _oralHealthScore -= 5;
    if (_oralHealthScore < 0) _oralHealthScore = 0;
    _saveData();
    notifyListeners();
  }

  void resetAlcoholFreeStreak() {
    _alcoholFreeDays = 0;
    _oralHealthScore -= 5;
    if (_oralHealthScore < 0) _oralHealthScore = 0;
    _saveData();
    notifyListeners();
  }

  void _saveData() {
    final uid = activeUserId;
    if (uid == null) return;
    prefs.setInt(storageKeyHealthMetric(uid, 'smokeFreeDays'), _smokeFreeDays);
    prefs.setInt(storageKeyHealthMetric(uid, 'alcoholFreeDays'), _alcoholFreeDays);
    prefs.setInt(storageKeyHealthMetric(uid, 'hydrationStreak'), _hydrationStreak);
    prefs.setInt(storageKeyHealthMetric(uid, 'oralHealthScore'), _oralHealthScore);
    if (_riskBreakdown != null) {
      prefs.setString(storageKeyHealthMetric(uid, 'riskBreakdown'), jsonEncode(_riskBreakdown));
    }
    if (_aiSummaryText != null) {
      prefs.setString(storageKeyHealthMetric(uid, 'aiSummaryText'), _aiSummaryText!);
    }
    if (_aiSource != null) {
      prefs.setString(storageKeyHealthMetric(uid, 'aiSource'), _aiSource!);
    }
    prefs.setBool(storageKeyHealthMetric(uid, 'isMachineLearning'), _isMachineLearning);

    FirebaseService.syncHealthMetrics(
      uid: uid,
      smokeFreeDays: _smokeFreeDays,
      alcoholFreeDays: _alcoholFreeDays,
      hydrationStreak: _hydrationStreak,
      oralHealthScore: _oralHealthScore,
    );
  }
}
