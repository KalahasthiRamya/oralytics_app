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
  
  // Health Score
  int _oralHealthScore = 78;

  // Notifications
  List<AppNotificationItem> _notifications = [];
  final String? userIdOverride;

  static String storageKeyReadNotificationIds(String uid) =>
      'oralytics_notifications_${uid}_read_ids';

  String? get activeUserId {
    if (userIdOverride != null) {
      final overrideId = userIdOverride!.trim();
      return overrideId.isNotEmpty ? overrideId : null;
    }
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final uid = prefs.getString('user_uid');
    if (isLoggedIn && uid != null && uid.trim().isNotEmpty) {
      return uid.trim();
    }
    return null;
  }

  HealthProvider(this.prefs, {this.userIdOverride, bool syncOnStart = true}) {
    _smokeFreeDays = prefs.getInt('smokeFreeDays') ?? 5;
    _alcoholFreeDays = prefs.getInt('alcoholFreeDays') ?? 3;
    _hydrationStreak = prefs.getInt('hydrationStreak') ?? 7;
    _oralHealthScore = prefs.getInt('oralHealthScore') ?? 78;

    _todayCigarettes = prefs.getInt('todayCigarettes') ?? 0;
    _todayDrinks = prefs.getInt('todayDrinks') ?? 0;
    _todayWaterLiters = prefs.getDouble('todayWaterLiters') ?? 0.0;
    _morningBrushed = prefs.getBool('morningBrushed') ?? false;
    _nightBrushed = prefs.getBool('nightBrushed') ?? false;
    
    _initNotifications();
    if (syncOnStart) {
      _fetchHealth();
      fetchDailySummary();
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

  void markNotificationAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index].isRead = true;
      _saveReadNotifications();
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
      _notifications[index].isRead = !_notifications[index].isRead;
      _saveReadNotifications();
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
      notifyListeners();
    }
  }

  void _saveReadNotifications() {
    final uid = activeUserId;
    if (uid == null) {
      // Unauthenticated session: fail safely without modifying shared or other user keys
      return;
    }
    final readIds = _notifications.where((n) => n.isRead).map((n) => n.id).toList();
    prefs.setStringList(storageKeyReadNotificationIds(uid), readIds);
  }

  void updateSessionUser({String? newUserId}) {
    _initNotifications();
    notifyListeners();
  }

  void setNotificationsForTesting(List<AppNotificationItem> items) {
    _notifications = items;
    notifyListeners();
  }
  
  Future<void> _fetchHealth() async {
    try {
      final res = await ApiService.getProfile();
      if (res['data'] != null && res['data']['oralHealthScore'] != null) {
        _oralHealthScore = res['data']['oralHealthScore'];
        _saveData();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Health provider sync notice: $e");
    }
  }

  int get smokeFreeDays => _smokeFreeDays;
  int get alcoholFreeDays => _alcoholFreeDays;
  int get hydrationStreak => _hydrationStreak;
  int get oralHealthScore => _oralHealthScore;
  double get moneySaved => (_smokeFreeDays * 120.0) + (_alcoholFreeDays * 150.0);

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
    prefs.setInt('todayCigarettes', _todayCigarettes);
    prefs.setInt('todayDrinks', _todayDrinks);
    prefs.setDouble('todayWaterLiters', _todayWaterLiters);
    prefs.setBool('morningBrushed', _morningBrushed);
    prefs.setBool('nightBrushed', _nightBrushed);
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
    prefs.setInt('smokeFreeDays', _smokeFreeDays);
    prefs.setInt('alcoholFreeDays', _alcoholFreeDays);
    prefs.setInt('hydrationStreak', _hydrationStreak);
    prefs.setInt('oralHealthScore', _oralHealthScore);

    final uid = prefs.getString('user_uid') ?? 'default_user';
    FirebaseService.syncHealthMetrics(
      uid: uid,
      smokeFreeDays: _smokeFreeDays,
      alcoholFreeDays: _alcoholFreeDays,
      hydrationStreak: _hydrationStreak,
      oralHealthScore: _oralHealthScore,
    );
  }
}
