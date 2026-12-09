import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WeeklyLimitsScreen extends StatefulWidget {
  final SharedPreferences? prefs;
  final Future<bool> Function(int goal, String updatedAt)? onSaveOverride;

  const WeeklyLimitsScreen({
    super.key,
    this.prefs,
    this.onSaveOverride,
  });

  static const String storageKeyWeeklyAlcoholLimit = 'oralytics_weekly_alcohol_limit';
  static const String storageKeyWeeklyLimitUpdatedAt = 'oralytics_weekly_limit_updated_at';
  static const int defaultWeeklyGoal = 2;

  /// Safely retrieves the persisted weekly alcohol goal, defaulting to 2 if missing, invalid, or out of range [0, 20].
  static int getSavedWeeklyGoal(SharedPreferences prefs) {
    if (prefs.containsKey(storageKeyWeeklyAlcoholLimit)) {
      final dynamic raw = prefs.get(storageKeyWeeklyAlcoholLimit);
      if (raw is int && raw >= 0 && raw <= 20) {
        return raw;
      } else if (raw is double && raw >= 0 && raw <= 20) {
        return raw.toInt();
      }
    }
    return defaultWeeklyGoal;
  }

  /// Persists the selected weekly alcohol goal (0 to 20) and update timestamp to SharedPreferences.
  static Future<bool> saveWeeklyGoal(
    SharedPreferences prefs,
    int goal, {
    String? updatedAt,
  }) async {
    try {
      if (goal < 0 || goal > 20) {
        return false;
      }
      final timestamp = updatedAt ?? DateTime.now().toIso8601String();
      final successGoal = await prefs.setInt(storageKeyWeeklyAlcoholLimit, goal);
      final successTime = await prefs.setString(storageKeyWeeklyLimitUpdatedAt, timestamp);
      return successGoal && successTime;
    } catch (e) {
      debugPrint('Error saving weekly goal: $e');
      return false;
    }
  }

  @override
  State<WeeklyLimitsScreen> createState() => _WeeklyLimitsScreenState();
}

class _WeeklyLimitsScreenState extends State<WeeklyLimitsScreen> {
  double _weeklyGoal = WeeklyLimitsScreen.defaultWeeklyGoal.toDouble();
  bool _isSaving = false;
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _loadSavedGoal();
  }

  Future<void> _loadSavedGoal() async {
    try {
      final prefs = widget.prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      final savedGoal = WeeklyLimitsScreen.getSavedWeeklyGoal(prefs);
      if (mounted) {
        setState(() {
          _weeklyGoal = savedGoal.toDouble();
        });
      }
    } catch (e) {
      debugPrint('Error loading saved weekly goal: $e');
    }
  }

  Color get _currentRiskColor {
    if (_weeklyGoal <= 4) return Colors.green;
    if (_weeklyGoal <= 10) return Colors.orange;
    return Colors.red;
  }

  IconData get _currentRiskIcon {
    if (_weeklyGoal <= 4) return Icons.check_circle;
    if (_weeklyGoal <= 10) return Icons.warning_amber_rounded;
    return Icons.dangerous;
  }

  String get _currentRiskMessage {
    if (_weeklyGoal <= 4) return 'Safe Level. Your enamel is protected.';
    if (_weeklyGoal <= 10) return 'Moderate Risk. Consider drinking more water.';
    return 'High Risk. Severe danger of dry mouth and erosion.';
  }

  Future<void> _saveGoal() async {
    if (_isSaving) return;

    final goal = _weeklyGoal.round().clamp(0, 20);

    setState(() => _isSaving = true);

    try {
      bool success = false;
      if (widget.onSaveOverride != null) {
        success = await widget.onSaveOverride!(
          goal,
          DateTime.now().toIso8601String(),
        );
      } else {
        final prefs = _prefs ?? widget.prefs ?? await SharedPreferences.getInstance();
        _prefs = prefs;
        success = await WeeklyLimitsScreen.saveWeeklyGoal(prefs, goal);
      }

      if (!mounted) return;

      if (success) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).maybePop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Weekly limit saved successfully!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to save weekly limit. Please try again.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving weekly limit: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(begin: Colors.green.withValues(alpha: 0.1), end: _currentRiskColor.withValues(alpha: 0.1)),
      duration: const Duration(milliseconds: 300),
      builder: (context, bgColor, child) {
        return Scaffold(
          backgroundColor: bgColor,
          appBar: AppBar(
            title: const Text('Weekly Limits Goal'),
            elevation: 0,
            backgroundColor: Colors.transparent,
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Spacer(),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 400),
                              transitionBuilder: (child, animation) => ScaleTransition(
                                scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                                child: child,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Icon(
                                  _currentRiskIcon,
                                  key: ValueKey<IconData>(_currentRiskIcon),
                                  size: 140,
                                  color: _currentRiskColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 32),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              child: Text(
                                '${_weeklyGoal.toInt()} drinks / week',
                                key: ValueKey<int>(_weeklyGoal.toInt()),
                                style: theme.textTheme.displayLarge?.copyWith(
                                  color: _currentRiskColor,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: 16),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              child: Text(
                                _currentRiskMessage,
                                key: ValueKey<String>(_currentRiskMessage),
                                style: theme.textTheme.titleMedium,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: 48),
                            TweenAnimationBuilder<Color?>(
                              tween: ColorTween(begin: Colors.green, end: _currentRiskColor),
                              duration: const Duration(milliseconds: 300),
                              builder: (context, sliderColor, child) {
                                return SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: sliderColor,
                                    inactiveTrackColor: sliderColor?.withValues(alpha: 0.2),
                                    thumbColor: sliderColor,
                                    trackHeight: 12.0,
                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 16.0),
                                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 32.0),
                                  ),
                                  child: Slider(
                                    value: _weeklyGoal,
                                    min: 0,
                                    max: 20,
                                    divisions: 20,
                                    onChanged: (val) => setState(() => _weeklyGoal = val),
                                  ),
                                );
                              },
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: _isSaving ? null : _saveGoal,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                height: 60,
                                decoration: BoxDecoration(
                                  color: _isSaving ? Colors.grey : _currentRiskColor,
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    if (!_isSaving)
                                      BoxShadow(color: _currentRiskColor.withValues(alpha: 0.4), blurRadius: 12, spreadRadius: 2),
                                  ],
                                ),
                                child: Center(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    child: _isSaving
                                        ? const SizedBox(
                                            height: 24,
                                            width: 24,
                                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                                          )
                                        : const Text(
                                            'Save Goal',
                                            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
