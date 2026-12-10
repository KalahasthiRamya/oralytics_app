import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/user_provider.dart';
import '../services/api_service.dart';
import 'login_screen.dart';

class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> with TickerProviderStateMixin {
  bool _shareData = true;
  bool _anonymousAnalytics = true;
  bool _publicProfile = false;

  late AnimationController _listController;
  final int _itemCount = 6; // 2 Headers, 3 Switches, 1 Button
  
  late AnimationController _dangerButtonController;
  late Animation<double> _dangerButtonScale;

  @override
  void initState() {
    super.initState();
    
    // Staggered list cascade
    _listController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    
    // Danger button pulse
    _dangerButtonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _dangerButtonScale = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _dangerButtonController, curve: Curves.easeInOut)
    );

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _listController.forward();
    });
    _loadPrivacySettings();
  }

  String _storageKey(String uid, String field) => 'oralytics_privacy_${uid}_$field';

  String? _resolveUid(SharedPreferences prefs) {
    try {
      final uid = context.read<UserProvider>().uid.trim();
      if (uid.isNotEmpty) return uid;
    } catch (_) {}
    final stored = prefs.getString('user_uid')?.trim();
    return (stored != null && stored.isNotEmpty) ? stored : null;
  }

  Future<void> _loadPrivacySettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = _resolveUid(prefs);
      if (uid != null && mounted) {
        setState(() {
          _shareData = prefs.getBool(_storageKey(uid, 'shareData')) ?? _shareData;
          _anonymousAnalytics = prefs.getBool(_storageKey(uid, 'anonymousAnalytics')) ?? _anonymousAnalytics;
          _publicProfile = prefs.getBool(_storageKey(uid, 'publicProfile')) ?? _publicProfile;
        });
      }

      final res = await ApiService.getProfile();
      if (!mounted) return;
      final ps = res['data']?['privacySettings'];
      if (ps is Map) {
        final share = ps['shareDataWithDentist'] is bool ? ps['shareDataWithDentist'] as bool : _shareData;
        final analytics = ps['anonymousAnalytics'] is bool ? ps['anonymousAnalytics'] as bool : _anonymousAnalytics;
        final pub = ps['publicRecoveryStories'] is bool ? ps['publicRecoveryStories'] as bool : _publicProfile;
        setState(() {
          _shareData = share;
          _anonymousAnalytics = analytics;
          _publicProfile = pub;
        });
        if (uid != null) {
          await prefs.setBool(_storageKey(uid, 'shareData'), share);
          await prefs.setBool(_storageKey(uid, 'anonymousAnalytics'), analytics);
          await prefs.setBool(_storageKey(uid, 'publicProfile'), pub);
        }
      }
    } catch (e) {
      debugPrint('Failed to load privacy settings: $e');
    }
  }

  Future<void> _updatePrivacySetting({
    bool? shareData,
    bool? anonymousAnalytics,
    bool? publicProfile,
  }) async {
    setState(() {
      if (shareData != null) _shareData = shareData;
      if (anonymousAnalytics != null) _anonymousAnalytics = anonymousAnalytics;
      if (publicProfile != null) _publicProfile = publicProfile;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = _resolveUid(prefs);
      if (uid != null) {
        await prefs.setBool(_storageKey(uid, 'shareData'), _shareData);
        await prefs.setBool(_storageKey(uid, 'anonymousAnalytics'), _anonymousAnalytics);
        await prefs.setBool(_storageKey(uid, 'publicProfile'), _publicProfile);
      }
      await ApiService.savePrivacySettings({
        'shareDataWithDentist': _shareData,
        'anonymousAnalytics': _anonymousAnalytics,
        'publicRecoveryStories': _publicProfile,
      });
    } catch (e) {
      debugPrint('Failed to persist privacy settings: $e');
    }
  }

  @override
  void dispose() {
    _listController.dispose();
    _dangerButtonController.dispose();
    super.dispose();
  }

  Animation<Offset> _getSlideAnimation(int index) {
    final start = (index / _itemCount) * 0.6;
    final end = start + 0.4;
    return Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  Animation<double> _getFadeAnimation(int index) {
    final start = (index / _itemCount) * 0.6;
    final end = start + 0.4;
    return Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy & Data'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          _buildAnimatedItem(0, Text('Data Sharing', style: theme.textTheme.headlineMedium)),
          const SizedBox(height: 16),
          
          _buildAnimatedItem(1, _buildTactileSwitch(
            theme: theme,
            title: 'Share Data with Dentist',
            subtitle: 'Allow connected clinics to view your oral health reports.',
            value: _shareData,
            onChanged: (val) => _updatePrivacySetting(shareData: val),
          )),
          const SizedBox(height: 12),
          
          _buildAnimatedItem(2, _buildTactileSwitch(
            theme: theme,
            title: 'Anonymous Analytics',
            subtitle: 'Help us improve Oralytics by sharing anonymous app usage data.',
            value: _anonymousAnalytics,
            onChanged: (val) => _updatePrivacySetting(anonymousAnalytics: val),
          )),
          const SizedBox(height: 32),
          
          _buildAnimatedItem(3, Text('Community', style: theme.textTheme.headlineMedium)),
          const SizedBox(height: 16),
          
          _buildAnimatedItem(4, _buildTactileSwitch(
            theme: theme,
            title: 'Public Recovery Stories',
            subtitle: 'Allow others to see your name when you post a community story.',
            value: _publicProfile,
            onChanged: (val) => _updatePrivacySetting(publicProfile: val),
          )),
          const SizedBox(height: 48),
          
          _buildAnimatedItem(5, Center(
            child: GestureDetector(
              onTapDown: (_) => _dangerButtonController.forward(),
              onTapUp: (_) => _dangerButtonController.reverse(),
              onTapCancel: () => _dangerButtonController.reverse(),
              onTap: _confirmAndDeleteAccount,
              child: ScaleTransition(
                scale: _dangerButtonScale,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.error.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: theme.colorScheme.error.withOpacity(0.5), width: 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_forever, color: theme.colorScheme.error),
                      const SizedBox(width: 8),
                      Text(
                        'Delete Account',
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )),
        ],
      ),
    );
  }

  void _confirmAndDeleteAccount() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 28),
            SizedBox(width: 8),
            Text('Delete Account?'),
          ],
        ),
        content: const Text(
          'Are you sure you want to delete your account? This action is permanent and will completely erase your profile, habit logs, health assessments, and clinical records according to medical data retention regulations.',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _executeAccountDeletion();
            },
            child: const Text('Permanently Delete'),
          ),
        ],
      ),
    );
  }

  void _executeAccountDeletion() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final res = await ApiService.deleteAccount();

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // dismiss progress dialog

    if (res['success'] == true) {
      await context.read<UserProvider>().logout();
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account and associated data deleted successfully.'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to delete account. Please try again.'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  Widget _buildAnimatedItem(int index, Widget child) {
    return SlideTransition(
      position: _getSlideAnimation(index),
      child: FadeTransition(
        opacity: _getFadeAnimation(index),
        child: child,
      ),
    );
  }

  Widget _buildTactileSwitch({
    required ThemeData theme,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.all(value ? 20 : 16),
      decoration: BoxDecoration(
        color: value ? theme.colorScheme.primary.withOpacity(0.08) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(value ? 20 : 16),
        border: Border.all(
          color: value ? theme.colorScheme.primary.withOpacity(0.3) : theme.colorScheme.outline.withOpacity(0.2),
          width: value ? 2 : 1,
        ),
        boxShadow: [
          if (value)
            BoxShadow(
              color: theme.colorScheme.primary.withOpacity(0.1),
              blurRadius: 10,
              spreadRadius: 2,
            )
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: value ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: theme.colorScheme.primary,
          ),
        ],
      ),
    );
  }
}
